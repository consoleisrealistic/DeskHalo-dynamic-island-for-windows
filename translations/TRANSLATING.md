# Translating DeskHalo: Simplified Chinese (zh-CN)

`zh-CN.json` holds 3,208 texts of DeskHalo 1.7.2. The English text is on the left, the Simplified Chinese on the right.

- 3,138 are translated. Almost all of them were written or checked by lingfengyannnnn.
- 70 are empty (`""`), mostly product names. DeskHalo shows those in English.

Part of the work is welcome too. You do not have to finish the whole file.

## Rules

1. Change only the right side. The left side must stay exactly as it is, or DeskHalo cannot find the text.
2. Keep `{n}`, `{d}`, `{app}` and `{coin}`. You can move them. They become a number, a day count, an app name or a coin.
3. Some texts begin or end with a space, a `·` or a line break because something is added there, such as `" days left"`. Keep the space where Chinese needs it and drop it where it does not.
4. Keep shortcuts such as `Ctrl + Alt + K` and typed examples such as `;addr`, `!!`, `#tag` and `@list`.
5. Leave product names in English: DeskHalo, Windows Hello, Spotify, GitHub, Gemini, Claude Code, Codex, OBS Studio.
6. Short is better. Buttons and labels have little room, about the width of the English text.
7. If a text should stay in English, or you are not sure what it means, leave it empty and list it in your message.
8. Save as UTF-8 JSON.

## What the words mean here

The machine translation got several of these wrong. The Chinese word is your choice. Please use the same one everywhere.

| English | Meaning in DeskHalo | Wrong today |
|---|---|---|
| Island | The bar at the top of the screen, like the Dynamic Island on an iPhone. Not a piece of land | 岛屿, 海岛 |
| Pill | The small, closed form of the island. Not medicine | 药丸 |
| Agent | An AI coding agent such as Claude Code. Not a secret agent | 特工 |
| Shelf | A place to drop files for a moment and take them out later. Not furniture | 书架, 货架, 置物架 |
| Notch | An island style that touches the top edge of the screen, like the notch of a MacBook | |
| Glow / Edge light | The coloured light around the island or the screen | |
| Pop-up | A short message that opens from the island and closes by itself | |
| Ambient | The full-screen music view with lyrics | |
| Teleprompter | A script that scrolls under the webcam while you talk | |
| Desktop widget | A small card on the desktop | |

## Sending it back

Attach the edited `zh-CN.json` to the issue, or open a pull request that changes this file. Tell us the name you want in the credits, or that you want none.
