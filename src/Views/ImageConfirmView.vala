/*-
 * Copyright 2026 elementary, Inc. (https://elementary.io)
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

public class Installer.ImageConfirmView : AbstractInstallerView {
    public ImageConfirmView () {
        Object (cancellable: true);
    }

    construct {
        var image = new Gtk.Image.from_icon_name ("drive-harddisk") {
            pixel_size = 128
        };

        title = _("Confirm Image Installation");

        var title_label = new Gtk.Label (title);

        unowned Configuration config = Configuration.get_default ();

        var warning_row = new DescriptionRow (
            _("This will <b>erase all data</b> on <b>%s</b> and write a prebuilt system image to it.").printf (config.disk),
            "dialog-warning-symbolic",
            "orange"
        );

        var encryption_row = new DescriptionRow (
            config.encryption_password != null
                ? _("Drive encryption will be enabled with the password you set.")
                : _("Drive encryption will not be enabled."),
            config.encryption_password != null ? "security-high-symbolic" : "security-low-symbolic",
            config.encryption_password != null ? "green" : "slate"
        );

        var message_box = new Gtk.ListBox () {
            selection_mode = BROWSE
        };
        message_box.add_css_class (Granite.STYLE_CLASS_RICH_LIST);
        message_box.add_css_class (Granite.STYLE_CLASS_BACKGROUND);
        message_box.append (warning_row);
        message_box.append (encryption_row);

        title_area.append (image);
        title_area.append (title_label);

        content_area.valign = CENTER;
        content_area.append (message_box);

        var back_button = new Gtk.Button.with_label (_("Back")) {
            action_name = "win.back"
        };

        var install_button = new Gtk.Button.with_label (_("Erase and Install"));
        install_button.add_css_class (Granite.CssClass.DESTRUCTIVE);
        install_button.clicked.connect (() => next_step ());

        action_box_end.append (back_button);
        action_box_end.append (install_button);
    }
}
