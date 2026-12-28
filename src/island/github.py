"""Read-only GitHub dashboard data, fetched off the Qt thread."""

import datetime as dt
import http.client
import logging
import json
import re
import threading
import time
import urllib.error
import urllib.parse
import urllib.request

from PySide6.QtCore import QObject, Property, Signal, Slot, QUrl
from PySide6.QtGui import QDesktopServices

from .base import prop

log = logging.getLogger(__name__)

API = 'https://api.github.com'
REPO = re.compile(r'[a-zA-Z0-9-]+/[a-zA-Z0-9_.-]+')
TABS = ('overview', 'repos', 'pulls', 'issues', 'actions', 'releases', 'commits', 'work', 'starred', 'inbox')
QUERY = """query {
  viewer {
    login
    contributionsCollection {
      contributionCalendar {
        totalContributions
        weeks { contributionDays { date contributionCount } }
      }
    }
  }
}"""


class GitHubError(Exception):
    pass


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if urllib.parse.urlparse(newurl).hostname == urllib.parse.urlparse(API).hostname:
            return super().redirect_request(req, fp, code, msg, headers, newurl)
        return None


def request(path, token, body=None):
    headers = {'Accept': 'application/vnd.github+json', 'User-Agent': 'DeskHalo',
               'X-GitHub-Api-Version': '2026-03-10'}
    if token:
        headers['Authorization'] = 'Bearer ' + token
    if body is not None:
        headers['Content-Type'] = 'application/json'
    req = urllib.request.Request(API + path, headers=headers,
                                 data=json.dumps(body).encode() if body is not None else None)
    try:
        with urllib.request.build_opener(NoRedirect()).open(req, timeout=8) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        if error.code == 401:
            raise GitHubError('GitHub rejected the token. Update it in Settings.') from None
        if error.code == 429 or (error.code == 403 and error.headers.get('X-RateLimit-Remaining') == '0'):
            reset = error.headers.get('X-RateLimit-Reset', '')
            delay = max(60, min(3600, int(reset) - int(time.time()))) if reset.isdigit() else 60
            raise GitHubError(f'GitHub rate limit reached. Try again in about {(delay + 59) // 60} min.') from None
        if error.code in (403, 404):
            raise GitHubError('GitHub could not grant access. Check the repository name and token permissions.') from None
        raise GitHubError(f'GitHub returned HTTP {error.code}.') from None
    except (OSError, ValueError, http.client.HTTPException):
        raise GitHubError('Could not reach GitHub or read its response. Try again.') from None


def activity(calendar, today=None):
    days = {dt.date.fromisoformat(day['date']): day['contributionCount']
            for week in calendar['weeks'] for day in week['contributionDays']}
    today = today or (max(days) if days else dt.date.today())
    current = today if days.get(today, 0) else today - dt.timedelta(days=1)
    streak = 0
    while days.get(current, 0):
        streak += 1
        current -= dt.timedelta(days=1)
    best = running = 0
    for offset in range(366):
        date = today - dt.timedelta(days=365 - offset)
        running = running + 1 if days.get(date, 0) else 0
        best = max(best, running)
    first = today - dt.timedelta(days=(today.weekday() + 1) % 7 + 25 * 7)
    graph = []
    for offset in range(26 * 7):
        date = first + dt.timedelta(days=offset)
        count = days.get(date, 0)
        graph.append(dict(date=date.isoformat(), count=count, future=date > today,
                          level=0 if count == 0 else 1 if count <= 2 else 2 if count <= 5 else 3 if count <= 10 else 4))
    return dict(total=calendar['totalContributions'], today=days.get(today, 0),
                streak=streak, best=best, days=graph)


def row(title, detail, state, url='', repo=''):
    return dict(title=title, detail=detail, state=state, url=url, repo=repo)


def repo_row(item):
    return row(item['full_name'], item.get('description') or 'No description',
               f"★ {item.get('stargazers_count', 0):,}", item.get('html_url', ''), item['full_name'])


def inbox_row(item):
    subject = item['subject']
    repo = item['repository']['full_name']
    target = subject.get('url') or ''
    match = re.search(r'/(pulls|issues)/(\d+)$', target)
    web = 'https://github.com/' + repo
    if match:
        web += ('/pull/' if match[1] == 'pulls' else '/issues/') + match[2]
    else:
        web = 'https://github.com/notifications'
    return row(subject['title'], repo, item.get('reason', '').replace('_', ' '), web)


def fetch(tab, token, repo, query):
    if tab == 'overview':
        result = request('/graphql', token, {'query': QUERY})
        viewer = (result.get('data') or {}).get('viewer')
        if not viewer or not viewer.get('contributionsCollection'):
            raise GitHubError('Contribution data is unavailable for this token.')
        return dict(account=viewer['login'], **activity(viewer['contributionsCollection']['contributionCalendar']))
    if tab == 'repos':
        if query:
            params = urllib.parse.urlencode({'q': query, 'per_page': 25})
            items = request('/search/repositories?' + params, token)['items']
        elif token:
            items = request('/user/repos?sort=updated&per_page=25', token)
        elif repo:
            items = [request('/repos/' + repo, token)]
        else:
            return []
        return [repo_row(item) for item in items]
    if tab == 'starred':
        return [repo_row(item) for item in request('/user/starred?sort=updated&per_page=25', token)]
    if tab == 'work':
        account = request('/user', token)['login']
        queries = (f'is:open is:pr author:{account}', f'is:open is:issue assignee:{account}')
        items = []
        for query in queries:
            params = urllib.parse.urlencode({'q': query, 'per_page': 15, 'sort': 'updated'})
            items.extend(request('/search/issues?' + params, token)['items'])
        items.sort(key=lambda item: item['updated_at'], reverse=True)
        return [row(item['title'], item['repository_url'].split('/repos/', 1)[-1],
                    'PR' if 'pull_request' in item else 'Issue', item['html_url']) for item in items]
    if tab == 'inbox':
        return [inbox_row(item) for item in request('/notifications?per_page=30', token)]
    path = '/repos/' + repo + '/'
    if tab == 'actions':
        runs = request(path + 'actions/runs?per_page=20', token)['workflow_runs']
        return [row(item.get('display_title') or item['name'],
                    f"{item['name']} · {item['head_branch']}",
                    item.get('conclusion') or item['status'], item['html_url']) for item in runs]
    if tab == 'commits':
        return [row(item['commit']['message'].splitlines()[0] if item['commit']['message'] else item['sha'][:7],
                    item['commit']['author']['name'], item['sha'][:7], item['html_url'])
                for item in request(path + 'commits?per_page=20', token)]
    if tab == 'releases':
        return [row(item.get('name') or item['tag_name'], (item.get('published_at') or '')[:10],
                    'Pre-release' if item['prerelease'] else item['tag_name'], item['html_url'])
                for item in request(path + 'releases?per_page=20', token)]
    if tab == 'issues':
        params = urllib.parse.urlencode({'q': f'repo:{repo} is:issue is:open', 'per_page': 30})
        items = request('/search/issues?' + params, token)['items']
    else:
        items = request(path + 'pulls?state=open&per_page=30', token)
    return [row(item['title'], '@' + (item.get('user') or {}).get('login', 'unknown'),
                '#' + str(item['number']), item['html_url']) for item in items]


class GitHub(QObject):
    chg = Signal()
    finished = Signal(int, str, object, str)
    streaked = Signal(object)
    rows = prop('QVariantList', 'rows', chg)
    overview = prop('QVariantMap', 'overview', chg)
    status = prop(str, 'status', chg)
    busy = prop(bool, 'busy', chg)
    tab = prop(str, 'tab', chg)

    def __init__(self, cfg, vault, demo=False):
        super().__init__()
        self.cfg, self.vault, self.demo = cfg, vault, demo
        self._rows, self._overview = [], {}
        self._status, self._tab, self._busy = '', 'overview', False
        self._token = vault.get('github_token')
        self._query = ''
        self._serial = 0
        self._pending = None
        self._worker = False
        self._closed = False
        self._cache = {}
        self._sworker = False
        self.finished.connect(self._done)
        self.streaked.connect(self._streaked)
        cfg.valueChanged.connect(self._config)

    @Property(bool, notify=chg)
    def connected(self):
        return bool(self._token)

    @Property(str, notify=chg)
    def repository(self):
        repo = self.cfg.value('ghrepo') or ''
        return repo if REPO.fullmatch(repo) else ''

    @Slot(str)
    def setToken(self, token):
        if self.demo:
            return
        token = token.strip()
        if any(ch.isspace() for ch in token) or not token.isascii() or len(token) > 512:
            self._status = 'Paste a GitHub personal access token without spaces.'
            self.chg.emit()
            return
        self.vault.put(github_token=token)
        self._token = token
        self._cache.clear()
        self._overview, self._rows = {}, []
        self.refresh()

    @Slot(str)
    @Slot(str, bool)
    def setRepo(self, repo, open_pulls=False):
        repo = repo.strip().removeprefix('https://github.com/').rstrip('/').removesuffix('.git')
        if repo and not REPO.fullmatch(repo):
            self._status = 'Enter a repository as owner/name.'
            self.chg.emit()
            return
        if open_pulls:
            self._tab = 'pulls'
        self.cfg.insert('ghrepo', repo)
        self.cfg.valueChanged.emit('ghrepo', repo)

    def _config(self, key, _):
        if key == 'ghrepo':
            self.refresh()

    @Slot(str)
    def select(self, tab):
        if tab in TABS:
            self._tab = tab
            self._load(False)

    @Slot(str)
    def search(self, query):
        self._query = query.strip()[:200]
        self.select('repos')

    @Slot()
    def refresh(self):
        self._load(True)

    def _load(self, fresh):
        if self._closed:
            return
        self._serial += 1
        self._pending = None
        tab, repo = self._tab, self.repository
        key = (tab, repo, self._query if tab == 'repos' else '')
        cached = self._cache.get(key)
        self._rows = cached[1] if cached and tab != 'overview' else []
        if not fresh and cached and time.monotonic() - cached[0] < 90:
            self._busy, self._status = False, ''
        elif self.demo:
            self._busy, self._status = False, 'GitHub requests are disabled in demo mode.'
        elif tab in ('overview', 'work', 'starred', 'inbox') and not self._token:
            self._busy, self._status = False, 'Connect a GitHub token in Settings to load this view.'
        elif tab not in ('overview', 'repos', 'work', 'starred', 'inbox') and not REPO.fullmatch(repo):
            self._busy, self._status = False, 'Select a repository from Repos or enter owner/name above.'
        elif tab == 'repos' and not (repo or self._token or self._query):
            self._busy, self._status = False, 'Search public repositories or enter owner/name above.'
        else:
            self._busy, self._status = True, ''
            self._pending = (self._serial, key, self._token)
            self._start()
        self.chg.emit()

    def _start(self):
        if self._worker or self._pending is None or self._closed:
            return
        serial, key, token = self._pending
        self._pending, self._worker = None, True
        tab, repo, query = key

        def work():
            try:
                value, error = fetch(tab, token, repo, query), ''
            except GitHubError as exc:
                value, error = None, str(exc)
            except Exception:
                log.exception('GitHub %s request failed', tab)
                value, error = None, 'GitHub returned an unexpected response.'
            if not self._closed:
                try:
                    self.finished.emit(serial, tab, (key, value), error)
                except RuntimeError:
                    pass  # Qt may already have torn down the dashboard.

        threading.Thread(target=work, name='github-dashboard', daemon=True).start()

    def _done(self, serial, tab, result, error):
        self._worker = False
        if serial == self._serial and not self._closed:
            self._busy, self._status = False, error
            key, value = result
            if not error:
                if len(self._cache) >= 32:
                    self._cache.pop(next(iter(self._cache)))
                self._cache[key] = (time.monotonic(), value)
                if tab == 'overview':
                    self._overview = value
                else:
                    self._rows = value
            self.chg.emit()
        self._start()

    @Slot()
    def streak(self):
        if self._sworker or self._closed or self.demo or not self._token:
            return
        self._sworker = True
        token = self._token

        def work():
            try:
                value = fetch('overview', token, '', '')
            except Exception as exc:
                log.info('GitHub streak refresh failed: %s', exc)
                value = None
            if not self._closed:
                try:
                    self.streaked.emit(value)
                except RuntimeError:
                    pass

        threading.Thread(target=work, name='github-streak', daemon=True).start()

    def _streaked(self, value):
        self._sworker = False
        if value and not self._closed:
            self._cache[('overview', self.repository, '')] = (time.monotonic(), value)
            self._overview = value
            self.chg.emit()

    @Slot(str)
    def open(self, address):
        url = QUrl(address)
        if url.scheme() == 'https' and url.host() == 'github.com' and not url.userInfo():
            QDesktopServices.openUrl(url)

    def stop(self):
        self._closed = True
        self._pending = None
