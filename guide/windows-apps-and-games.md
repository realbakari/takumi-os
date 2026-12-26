# Run Windows apps and games

Use a program made for Windows, play games from Steam and other stores, and connect a game controller.

<!-- words: microsoft exe virtual machine vm wine bottles office steam epic gog xbox controller gamepad minecraft proton -->

## Choose a way to run a Windows program

<!-- words: install windows app exe msi setup wine bottles office photoshop -->

There are three ways, and the first that covers your program is the quickest to set up:

| You need | Use |
|---|---|
| Word, Excel, PowerPoint, Outlook or Teams | Microsoft's web versions: [get them as apps](apps.md) |
| One small or older program | **Get Bottles**, which runs some Windows programs without Windows |
| A program that needs Windows itself | Windows in a window, below |

To get Bottles, type `bottles` in the Palette, the search that opens with `Super+Space`, and press Enter. `Super` is the
Windows key, or Command on a Mac keyboard.
<!-- try: get bottles | Find Bottles -->

## Set up Windows in a window

Takumi can run Windows 11 beside your other apps. You need the following:

- At least 8 GB of memory, and 40 GB free in your home folder.
- A processor that can run virtual machines. If Takumi says this is off, turn on **Intel VT-x** or **AMD-V** in the
  computer's own startup settings.
- A Windows license of your own. Without one, Windows runs but is not activated.

> [!NOTE]
> This has not been tested on a real computer yet. If it does not work on yours, try Bottles.

Then set it up:

1. In the Palette, type `set up windows` and choose **Set up Windows**.
   <!-- try: set up windows | Set up Windows -->
2. Read how much memory and disk space Windows will use, then press Enter. Takumi may ask for your password.
3. Wait while it downloads about 7 GB and installs itself, which takes 20 to 40 minutes. You can close the Palette.
4. When a message says that Windows is ready, type `windows` in the Palette and open the **Windows** app.

Windows opens full screen, with sound and a shared clipboard. To exchange files, use the `Windows` folder in your home
folder. It appears on the Windows desktop as the Shared folder.

> [!WARNING]
> Closing the window shuts Windows down. Save your work in Windows first.

## Remove Windows

To get the space back, type `remove windows` in the Palette and choose **Remove Windows**. This deletes everything
inside Windows. The `Windows` folder in your home folder stays.

## Get Steam

Steam runs on computers with an Intel or AMD processor:

1. In the Palette, type `steam` and choose **Get Steam**.
   <!-- try: get steam | Find Steam -->
2. Read which graphics drivers it adds, then press Enter.
3. Type your password. Takumi also updates the system's own software in this step, so it can take a while.
4. In the Palette, type `steam` and press Enter to open it.

## Show the frame rate in a Steam game

Takumi installs two helpers with Steam: one gives a game the computer's full speed, and one shows its frame rate. Turn
them on for each game:

1. In Steam, open the game's properties.
2. Paste this line into the launch options:

```
gamemoderun mangohud %command%
```

## Get games from other stores

Type `games` in the Palette to see all of these:
<!-- try: get games | See game apps -->

| Choose | To play |
|---|---|
| **Get Heroic** | games from Epic, GOG and Amazon |
| **Get Lutris** | games from other stores |
| **Get RetroArch** | classic console games |
| **Get Moonlight** | games running on another computer of yours |
| **Get GeForce NOW**, **Get Xbox Cloud Gaming** | games running on the internet |
| **Get Prism Launcher** | Minecraft |

## Connect a game controller

An Xbox controller works as soon as you plug in its cable. To use one without a cable:

1. Hold the pairing button on top of the controller until the Xbox button blinks fast.
2. In the Palette, type `pair`, choose the controller and press Enter.
   <!-- try: pair | Pair a controller -->

Microsoft's Xbox Wireless Adapter, the USB stick, does not work with Takumi.

## Learn more

- [Get and manage apps](apps.md): install, update and remove other apps.
- [Bluetooth](bluetooth-and-phones.md): fix a controller that does not connect.
- [Screens](screens.md): set the size and refresh rate of the screen you play on.
