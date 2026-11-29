/*-
 * Copyright 2017–2021 elementary, Inc. (https://elementary.io)
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 */

public class Installer.TryInstallView : AbstractInstallerView {
    public signal void custom_step ();

    construct {
        var type_image = new Gtk.Image.from_icon_name (Application.get_default ().application_id) {
            pixel_size = 128
        };

        title = _("Try or Install");

        var type_label = new Gtk.Label (title);

        // Force the user to make a conscious selection, not spam "Next"
        var no_selection = new Gtk.CheckButton () {
            active = true
        };

        var demo_button = new InstallTypeButton (
            _("Try Demo Mode"),
            "dialog-question",
            _("Changes will not be saved, and data from your previous OS will be unchanged. Performance and features may not reflect the installed experience.")
        ) {
            group = no_selection
        };

        var clean_install_button = new InstallTypeButton (
            _("Erase Disk and Install"),
            "edit-clear",
            _("Erase everything and install a fresh copy of %s.").printf (Utils.get_pretty_name ())
        ) {
            group = no_selection
        };

        var legacy_auto_button = new InstallTypeButton (
            _("Classic install"),
            "system-run",
            _("Install classic edition, update with APT.")
        ) {
            group = no_selection
        };

        var legacy_custom_button = new InstallTypeButton (
            _("Manually partitioned classic install"),
            "drive-harddisk",
            _("Create, resize, or otherwise manage partitions manually. This method may lead to data loss.")
        ) {
            group = no_selection
        };

        var type_box = new Gtk.Box (VERTICAL, 6) {
            valign = CENTER,
        };

        type_box.append (demo_button);
        type_box.append (clean_install_button);

        var legacy_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 6);
        legacy_box.append (legacy_auto_button);
        legacy_box.append (legacy_custom_button);

        type_box.append (new Gtk.Separator (Gtk.Orientation.HORIZONTAL));

        var legacy_expander = new Gtk.Expander (_("Legacy Options")) {
            child = legacy_box
        };

        type_box.append (legacy_expander);

        var type_scrolled = new Gtk.ScrolledWindow () {
            child = type_box,
            hscrollbar_policy = NEVER,
            propagate_natural_height = true,
            vexpand = true
        };

        title_area.append (type_image);
        title_area.append (type_label);

        content_area.append (type_scrolled);

        var back_button = new Gtk.Button.with_label (_("Back")) {
            action_name = "win.back"
        };

        var next_button = new Gtk.Button.with_label (_("Next")) {
            sensitive = false
        };
        next_button.add_css_class (Granite.CssClass.SUGGESTED);

        action_box_end.append (back_button);
        action_box_end.append (next_button);



        demo_button.toggled.connect (() => {
            if (demo_button.active) {
                next_button.label = demo_button.title;
                next_button.sensitive = true;
            }
        });

        clean_install_button.toggled.connect (() => {
            if (clean_install_button.active) {
                next_button.label = clean_install_button.title;
                next_button.sensitive = true;
            }
        });

        legacy_auto_button.toggled.connect (() => {
            if (legacy_auto_button.active) {
                next_button.label = _("Classic Install");
                next_button.sensitive = true;
            }
        });

        legacy_custom_button.toggled.connect (() => {
            if (legacy_custom_button.active) {
                next_button.label = _("Custom Install");
                next_button.sensitive = true;
            }
        });

        next_button.clicked.connect (() => {
            if (demo_button.active) {
                Utils.demo_mode ();
                return;
            }
            InstallerDaemon.Backend backend;
            if (clean_install_button.active) {
                    backend = InstallerDaemon.Backend.REPART;
            } else {
                    backend = InstallerDaemon.Backend.DISTINST;
            }

            try {
                if (!Installer.App.test_mode) {
                    Daemon.get_default ().set_backend (backend);
                }
                info ("Set backend to: %s", backend.to_string ());
            } catch (GLib.Error e) {
                critical ("Could not set backend to %s", e.message);
                sensitive = false;
                return;
            }

            if (clean_install_button.active) {
                next_step (); // backend = REPART
            } else if (legacy_auto_button.active) {
                next_step (); // backend = DISTINST
            } else if (legacy_custom_button.active) {
                custom_step ();
            }
        });
    }
}
