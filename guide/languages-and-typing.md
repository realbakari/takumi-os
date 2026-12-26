# Languages and typing

<!-- words: translate locale keyboard layout input method ime accent dictation voice typing spanish french german japanese korean chinese -->

Change the language of your computer, add a keyboard, type accents or Chinese, Japanese and Korean, and speak instead
of typing. Everything starts in the Palette, the search that opens with `Super+Space`.

## Change the language

The language belongs to the computer, so every account and the login screen follow it:

1. In the Palette, type `language`.

   <!-- try: language | Show languages -->
2. Choose a language. If yours is not in the list, type its name, in English or in its own words.
3. Type your password when the Core asks.
4. Log out and in again. Your apps now speak the language.

Takumi's own words come in English, Spanish, French, German, Portuguese (Brazil), Japanese, Chinese (Simplified) and
Swahili. In other languages your apps change, and Takumi stays in English.

## Change how dates and numbers look

You can keep your language and write dates, numbers and paper sizes as another country does:

1. In the Palette, type `formats` and the country, such as `formats germany`.

   <!-- try: formats | Show date and number formats -->
2. Choose the row and press Enter.

## Add a keyboard

You can have up to four keyboards:

1. In the Palette, type `keyboard` and a language or country, such as `keyboard french`.

   <!-- try: keyboard | Show your keyboards -->
2. Choose the row that starts with **Add the**.
3. Type your password when the Core asks.

With two or more, a keyboard mark shows in the Core, the bar at the bottom of the screen. Click it to change keyboard.
There is no key for this yet, except for keyboards without Latin letters, such as Russian: press left `Alt` and right
`Alt` together.

To remove one, type `keyboard` and choose its **Remove the** row. The first keyboard in the list is the one you type
your password with when the computer starts.

## Type accents on any keyboard

One key can start an accented letter, without a second keyboard. To choose Right Alt, open the terminal with
`Super+Return` and run this line:

```
takumi keys compose right-alt
```

Type your password when the Core asks. Then press Right Alt, let go, and press two keys that look like the letter:

- `'` then `e` types é.
- `"` then `u` types ü.
- `s` then `s` types ß.

To undo it, run `takumi keys compose off`.

## Type Chinese, Japanese or Korean

Takumi installs what these languages need:

1. In the Palette, type `japanese`, `korean` or `chinese`.

   <!-- try: type japanese | Look for Type Japanese -->
2. Choose the row that starts with **Type**. For Chinese, choose Pinyin, Zhuyin or Cangjie.
3. Type your password when the Core asks.
4. Press `Ctrl+Space` to go between your keyboard and the new one.

To stop, type the language again and choose the row that starts with **Stop typing**. Some apps, such as Visual Studio
Code and Slack, do not support this yet.

## Speak instead of typing

Dictation types what you say. Your voice never leaves the computer:

1. Click where the words should go.
2. Press `Super+H` and speak.
3. Press `Super+H` again. Your words appear.

The first time, the Palette opens on **Set up dictation**. Press Enter to download what it needs, up to 574 MB.

<!-- try: set up dictation | Open Set up dictation -->

If the Core says "Nothing heard", speak closer to the microphone and try again. Dictation stops by itself after five
minutes. It does not understand commands such as "new line" yet.

## Learn more

- [Copy, paste and emoji](copy-paste-emoji.md): type a symbol or an emoji by its name.
- [Accessibility](accessibility.md): bigger text and the screen reader.
- [Sound](sound.md): choose and test a microphone.
