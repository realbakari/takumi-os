# Wi-Fi and networks

Join a Wi-Fi network, sign in at a hotel or a school, and share your connection with a visitor.

<!-- words: internet wireless router online eduroam cable ethernet hotspot connection password -->

## Join a Wi-Fi network

<!-- words: connect to wifi internet password -->

The Palette, the search that opens with `Super+Space`, lists the networks around you. `Super` is the Windows key, or
Command on a Mac keyboard. To join a network:

1. Press `Super+Space` and type `wifi`.
2. Choose a network with the arrow keys and press Enter.
3. If the network asks for a password, type it and press Enter. **Show**, at the end of the field, shows what you typed.

   <!-- try: wifi | Show the networks nearby -->

The Core, the bar at the bottom of the screen, says **Connected to** and the network's name. From then on, the computer
joins that network by itself.

If the password is wrong, the field shakes and asks again. A password that starts or ends with a space does not work yet.

## Turn Wi-Fi on or off

The switch is in Quick settings, the panel with the switches you use most:

1. Press `Super+I`.
2. Press the **Wi-Fi** switch.

## Sign in at a hotel, café or airport

Many public networks want you to accept terms on a web page first. Takumi opens that page in your browser a few seconds
after you join.

If the page does not open, or you closed it:

1. In the Palette, type `hotel`.
2. Choose **Open the Wi-Fi sign-in page**.

<!-- try: hotel | Open the sign-in page -->

## Join a network at work or school

These networks, such as eduroam, ask for a username as well as a password:

1. In the Palette, type `wifi` and choose the network. Its row says **Work or school sign-in**.
2. Type your username. At a school, it is usually your email address there.
3. Type your password.
4. Press Enter to accept the server domain Takumi offers, or type the one from your IT department's Wi-Fi page.

The domain proves that the network is the real one, so a copy of it cannot collect your password. Networks that need a
certificate file or an installer from the IT department do not work yet.

## Join a hidden network

A hidden network does not show in the list, so you need its exact name:

1. In the Palette, type `hidden` and choose **Join a hidden network**.
2. Type the network's name and press Enter.
3. Type its password, or press Enter if it has none.

<!-- try: hidden | Join a hidden network -->

## Share the Wi-Fi with a visitor

While you are connected, a phone can join by scanning a code on your screen:

1. In the Palette, type `share wifi` and choose **Share Wi-Fi**.
2. Point the phone's camera at the code.
3. Optional: To show the password as well, press Enter.

<!-- try: share wifi | Share Wi-Fi -->

## Use a network cable

Plug the cable in. The network mark in the Core changes from Wi-Fi arcs to a socket when you are connected.

## Give a phone or tablet this computer's internet

This computer can make a Wi-Fi network of its own, called a hotspot. For now, you start it in a terminal:

```
takumi wifi hotspot on
```

It shows the hotspot's name, its password and a code to scan. Most computers leave their own Wi-Fi while the hotspot is
on, so use a network cable for the internet. To stop, run `takumi wifi hotspot off`.

## Forget a network

Forget a network when you no longer want to join it, or to start again with its password:

1. In the Palette, type `forget` and the first letters of the network's name.
2. Choose **Forget** with that name, and confirm.

## Fix slow Wi-Fi

First find out how fast the internet is:

1. In the Palette, type `speed` and choose **Test the internet speed**.
2. Wait about 20 seconds. The Core shows the download speed, the upload speed and the delay.

<!-- try: speed | Test the internet speed -->

If you are close to the router and it is still slow, type `wifi band` and choose **Keep Wi-Fi to 5 GHz**. It is faster,
but it does not reach as far. To go back, choose **Let the computer choose the band**. These rows show only when your
network has more than one band.

If 5 GHz or 6 GHz networks are missing, check your time zone. Takumi takes the Wi-Fi rules of your country from it.

## Learn more

- [Use a VPN and the firewall](vpn-and-firewall.md): reach your work's network, and choose what others can reach here.
- [Fix a problem](when-something-is-wrong.md): what to do when there is no internet at all.
- [Send files to people nearby](phone.md): phones and computers on the same Wi-Fi.
