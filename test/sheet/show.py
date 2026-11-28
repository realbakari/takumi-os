#!/usr/bin/env python3
"""Show test/sheet/controls.ui as a libadwaita app, the way Takumi's bundled apps are built, so the app
skin (default/app-colours/gtk.css) is seen on every control in every state.

    python3 test/sheet/show.py           the system's light or dark
    python3 test/sheet/show.py light     forced light
    python3 test/sheet/show.py dark      forced dark

Needs python-gobject, GTK 4 and libadwaita. See docs/look.md."""
import os
import sys

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
from gi.repository import Adw, Gtk  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))


def activate(app):
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    schemes = {"light": Adw.ColorScheme.FORCE_LIGHT, "dark": Adw.ColorScheme.FORCE_DARK}
    if mode in schemes:
        Adw.StyleManager.get_default().set_color_scheme(schemes[mode])
    builder = Gtk.Builder.new_from_file(os.path.join(HERE, "controls.ui"))
    plain = builder.get_object("window")
    body = plain.get_child()
    plain.set_child(None)
    view = Adw.ToolbarView()
    header = Adw.HeaderBar()
    header.pack_start(Gtk.Button(label="Open"))
    header.pack_end(Gtk.Button(icon_name="open-menu-symbolic"))
    header.pack_end(Gtk.Button(icon_name="system-search-symbolic"))
    view.add_top_bar(header)
    view.set_content(body)
    win = Adw.ApplicationWindow(application=app, title="Controls", default_width=1180, default_height=900)
    win.set_content(view)
    win.present()


app = Adw.Application(application_id="org.takumi.ControlSheet")
app.connect("activate", activate)
app.run(None)
