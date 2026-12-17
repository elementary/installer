/*
 * Copyright 2021 elementary, Inc.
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

public class Installer.Daemon {
    // Wait up to 10 minutes for DBus calls to timeout. Some of the Distinst disk probe operations seem to take around 600 seconds (10 minutes).
    // Some systems may require more time for probing partitions.

    private const int DBUS_TIMEOUT_MSEC = 600 * 1000;

    [DBus (name = "io.elementary.InstallerDaemon")]
    private interface InstallerInterface : GLib.DBusProxy {
        public signal void on_error (InstallerDaemon.Error error);
        public signal void on_status (InstallerDaemon.Status status);
        public signal void on_log_message (InstallerDaemon.LogLevel level, string message);

        public abstract InstallerDaemon.PartitionTable bootloader_detect () throws GLib.Error;

        public async abstract InstallerDaemon.DiskInfo get_disks (bool get_partitions = false) throws GLib.Error;
        public async abstract uint64 get_minimum_disk_size () throws GLib.Error;
        public async abstract int decrypt_partition (string path, string pv, string password) throws GLib.Error;
        public async abstract InstallerDaemon.Disk get_logical_device (string pv) throws GLib.Error;
        public async abstract void install_with_default_disk_layout (InstallerDaemon.InstallConfig config, string disk, bool encrypt, string encryption_password) throws GLib.Error;
        public async abstract void install_with_custom_disk_layout (InstallerDaemon.InstallConfig config, InstallerDaemon.Mount[] disk_config, InstallerDaemon.LuksCredentials[] luks) throws GLib.Error;
        public async abstract void set_demo_mode_locale (string locale) throws GLib.Error;
        public async abstract void trigger_demo_mode () throws GLib.Error;
    }

    public signal void on_error (InstallerDaemon.Error error);
    public signal void on_status (InstallerDaemon.Status status);
    public signal void on_log_message (InstallerDaemon.LogLevel level, string message);

    private InstallerInterface daemon;

    private Daemon () {
        try {
            daemon = Bus.get_proxy_sync (BusType.SYSTEM, "io.elementary.InstallerDaemon", "/io/elementary/InstallerDaemon");
        } catch (Error e) {
            critical ("Unable to connect to daemon: %s", e.message);
            return;
        }

        daemon.g_default_timeout = DBUS_TIMEOUT_MSEC;

        daemon.on_error.connect ((error) => on_error (error));
        daemon.on_status.connect ((status) => on_status (status));
        daemon.on_log_message.connect ((level, message) => on_log_message (level, message));
    }

    public InstallerDaemon.PartitionTable bootloader_detect () {
        if (daemon == null) {
            return fallback_bootloader_detect ();
        }

        try {
            return daemon.bootloader_detect ();
        } catch (Error e) {
            return fallback_bootloader_detect ();
        }
    }

    private InstallerDaemon.PartitionTable fallback_bootloader_detect () {
        var efi_file = GLib.File.new_for_path ("/sys/firmware/efi");
        if (efi_file.query_exists ()) {
            return InstallerDaemon.PartitionTable.GPT;
        } else {
            return InstallerDaemon.PartitionTable.MSDOS;
        }
    }

    public async InstallerDaemon.DiskInfo get_disks (bool get_partitions = false) throws GLib.Error {
        if (daemon == null) {
            throw new GLib.IOError.FAILED ("Not connected to installer daemon");
        }

        return yield daemon.get_disks (get_partitions);
    }

    public async int decrypt_partition (string path, string pv, string password) throws GLib.Error {
        if (daemon == null) {
            throw new GLib.IOError.FAILED ("Not connected to installer daemon");
        }

        return yield daemon.decrypt_partition (path, pv, password);
    }

    public async InstallerDaemon.Disk get_logical_device (string pv) throws GLib.Error {
        if (daemon == null) {
            throw new GLib.IOError.FAILED ("Not connected to installer daemon");
        }

        return yield daemon.get_logical_device (pv);
    }

    public async uint64 get_minimum_disk_size () throws GLib.Error {
        if (daemon == null) {
            throw new GLib.IOError.FAILED ("Not connected to installer daemon");
        }

        return yield daemon.get_minimum_disk_size ();
    }

    public async void install_with_default_disk_layout (InstallerDaemon.InstallConfig config, string disk, bool encrypt, string encryption_password) throws GLib.Error {
        if (daemon == null) {
            throw new GLib.IOError.FAILED ("Not connected to installer daemon");
        }

        yield daemon.install_with_default_disk_layout (config, disk, encrypt, encryption_password);
    }

    public async void install_with_custom_disk_layout (InstallerDaemon.InstallConfig config, InstallerDaemon.Mount[] disk_config, InstallerDaemon.LuksCredentials[] luks) throws GLib.Error {
        if (daemon == null) {
            throw new GLib.IOError.FAILED ("Not connected to installer daemon");
        }

        yield daemon.install_with_custom_disk_layout (config, disk_config, luks);
    }

    public async void set_demo_mode_locale (string locale) throws GLib.Error {
        if (daemon == null) {
            throw new GLib.IOError.FAILED ("Not connected to installer daemon");
        }

        yield daemon.set_demo_mode_locale (locale);
    }

    public async void trigger_demo_mode () throws GLib.Error {
        if (daemon == null) {
            throw new GLib.IOError.FAILED ("Not connected to installer daemon");
        }

        yield daemon.trigger_demo_mode ();
    }

    public void start_install_script (string disk_path) throws GLib.Error {
        var script_path = "/usr/bin/elementary-install";

        string[] argv = { script_path, "--disk", disk_path };

        Subprocess subprocess;
        try {
            subprocess = new Subprocess.newv (argv, SubprocessFlags.STDOUT_PIPE | SubprocessFlags.STDERR_MERGE);
        } catch (GLib.Error e) {
            on_error (InstallerDaemon.Error () { step = InstallerDaemon.Step.PARTITION, err = -1 });
            throw e;
        }

        new Thread<void*> ("elementary-install", () => {
            try {
                unowned InputStream? stdout_pipe = subprocess.get_stdout_pipe ();
                if (stdout_pipe != null) {
                    read_log_lines (stdout_pipe);
                }

                subprocess.wait ();

                int exit_status = subprocess.get_exit_status ();
                if (exit_status == 0) {
                    Idle.add (() => {
                        on_status (InstallerDaemon.Status () { step = InstallerDaemon.Step.INIT, percent = 100 });
                        return GLib.Source.REMOVE;
                    });
                } else {
                    Idle.add (() => {
                        on_error (InstallerDaemon.Error () { step = InstallerDaemon.Step.PARTITION, err = exit_status });
                        return GLib.Source.REMOVE;
                    });
                }
            } catch (GLib.Error e) {
                critical ("Failed to run elementary-install: %s", e.message);
                Idle.add (() => {
                    on_error (InstallerDaemon.Error () { step = InstallerDaemon.Step.PARTITION, err = -1 });
                    return GLib.Source.REMOVE;
                });
            }

            return null;
        });
    }

    private void read_log_lines (InputStream stream) throws GLib.Error {
        var data_stream = new DataInputStream (stream);

        string? line = null;
        while ((line = data_stream.read_line (null, null)) != null) {
            emit_log_message (line);
        }
    }

    private void emit_log_message (string message) {
        Idle.add (() => {
            on_log_message (InstallerDaemon.LogLevel.INFO, message);
            return GLib.Source.REMOVE;
        });
    }

    private static Daemon? _instance = null;
    public static unowned Daemon get_default () {
        if (_instance != null) {
            return _instance;
        }

        _instance = new Daemon ();
        return _instance;
    }
}
