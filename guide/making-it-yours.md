# Look and feel

Change how Takumi looks: its colors, background, fonts and text size, and the place of the Core, the bar you see at the
bottom of the screen.
<!-- words: appearance personalization wallpaper background dark mode light mode transparency taskbar dock colour customize icons -->

Everything here starts in the **Palette**, the search that opens with `Super+Space`.

## Choose a theme

A theme sets the colors and the background of the desktop and your apps. Takumi comes with 80, dark and light:

1. Press `Super+Space` and type `theme`. The themes show as pictures.
2. Optional: choose **Dark** or **Light** at the top to see only those.
3. Move through them with the arrow keys. Each one shows on the whole desktop.
4. Press Enter to keep the one you see, or `Esc` to keep yours.

<!-- try: theme | See the themes -->

If you know its name, type that: `matcha` or `nord`.

## Choose the time of day

Each theme has four looks: dawn, day, dusk and night. They follow the clock, so the screen is warmer in the evening and
darker at night. To keep one of them:

1. Press `Super+Space` and type `theme`.
2. Click **Dawn**, **Day**, **Dusk** or **Night** above the pictures.

Click **Auto** to follow the clock again.

## Change the background

Many themes have more than one picture. Press `Super+Ctrl+B` for the next one. After the last picture comes a plain sky
in the theme's colors.

To use a photo of your own, make a theme from it:

1. Press `Super+Space` and type `picture`.
2. Choose **Make a theme from a picture…**.
3. Choose a photo. The new theme shows on the desktop, with your photo as its background.
4. Press Enter to use it, or `Esc` to keep yours.

<!-- try: picture | Use a photo -->

The colors come from the photo, and are adjusted so that text is clear to read. The theme stays in the list, under the name
of the photo.

## Change the font

There is one font for apps and menus, and one for code and the terminal:

1. Press `Super+Space` and type `fonts`. Each font is shown in its own letters.
2. Choose a font and press Enter.

<!-- try: fonts | See the fonts -->

A row that starts with **Get** is a font you do not have yet. Choose it to install it with your password. Some apps show
the new font the next time you open them.

## Change the text size

This changes only text, in the Core and in your apps:

1. Press `Super+Space` and type `text size`.
2. Choose the row that starts with **Text bigger** or **Text smaller**.

<!-- try: text size | Change the text size -->

To make everything bigger, windows and pictures included, see [screens](screens.md).

## Match your browser and terminal

Browsers and the terminal prompt keep their own colors until you ask:

- For Firefox, Chromium, Chrome and Brave, type `browser colours` and choose **Colour the browsers with the theme**.
- For the terminal, type `prompt` and choose **Terminal prompt in the theme's colours**.

<!-- try: browser colours | Color the browsers -->

Firefox changes the next time it starts. Chromium needs your password, and needs you to choose the row again after you
change theme.

Choose the same row again to go back to the usual colors.

## Make windows see-through

With glass on, the terminal and your apps let the background show through, softly blurred:

1. Press `Super+Space` and type `glass`.
2. Choose **Turn glass on**.

<!-- try: glass | Turn on glass -->

An open app changes the next time you start it. Windows stay solid while high contrast is on.

## Move the Core to the top

You can keep the Core at the top of the screen instead:

1. Press `Super+Space` and type `capsule`.
2. Choose **Capsule at the top**. The Palette and Quick settings now open downward from it.

<!-- try: capsule | Move the Core -->

Choose the row again to put it back at the bottom.

## Change the space between windows

Press `Super+Backspace` to remove the space between windows, and again to bring it back.

To choose the size of the space, or to add keys of your own, edit a file:

1. Open `~/.config/niri/takumi/overrides.kdl` in Text Editor. The `~` stands for your home folder.
2. Add the lines you want. This example makes the space 16 instead of 10:

   ```
   layout {
       gaps 16
   }
   ```

3. Save the file. The windows move apart.

> [!WARNING]
> Do not edit `defaults.kdl` in the same folder. An update can replace it.

## Learn more

These pages change other parts of how Takumi looks:

- [Screens](screens.md): size, brightness and night light.
- [Accessibility](accessibility.md): high contrast, a bigger pointer and less motion.
- [Workspaces](workspaces.md): what shows when you see all your work.
