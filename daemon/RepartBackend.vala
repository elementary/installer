/*
 * Copyright 2021-2026 elementary, Inc. (https://elementary.io)
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

[DBus (name = "io.elementary.InstallerDaemon.Repart")]
public class InstallerDaemon.RepartBackend : GLib.Object {
    public signal void on_log_message (InstallerDaemon.LogLevel level, string message);
    public signal void on_status (InstallerDaemon.Status status);
    public signal void on_error (InstallerDaemon.Error error);

    public void start_install_script (string disk_path, string encryption_method, string encryption_password) throws GLib.Error {
        var script_path = "/usr/bin/elementary-install";

        string[] argv = { script_path, "--disk", disk_path };
        if (encryption_method != "") {
            argv += "--encryption";
            argv += encryption_method;
        }

        var subprocess = new Subprocess.newv (
            argv,
            SubprocessFlags.STDIN_PIPE | SubprocessFlags.STDOUT_PIPE | SubprocessFlags.STDERR_MERGE
        );

        new Thread<void*> ("elementary-install", () => {
            try {
                unowned OutputStream? stdin_pipe = subprocess.get_stdin_pipe ();
                if (stdin_pipe != null) {
                    if (encryption_password != "") {
                        var stdin_stream = new DataOutputStream (stdin_pipe);
                        stdin_stream.put_string (encryption_password + "\n");
                    }
                    stdin_pipe.close ();
                }

                unowned InputStream? stdout_pipe = subprocess.get_stdout_pipe ();
                if (stdout_pipe != null) {
                    read_log_lines (stdout_pipe);
                }

                subprocess.wait ();

                int exit_status = subprocess.get_exit_status ();
                if (exit_status == 0) {
                    Idle.add (() => {
                        on_status (InstallerDaemon.Status () { step = InstallerDaemon.Step.BOOTLOADER, percent = 100 });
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
}
