"""Runs before everything else in the built app. An agent waits for its hook at every step, so the hook starts right here,
without the parts that only the island needs."""
import sys


def early():
    if sys.argv[1:3] != ['--helper', 'hook']:
        return
    from island.dll import dlls
    dlls()
    from island.agents import hook
    del sys.argv[1:3]
    hook.main()


early()
del early
