vala_files = [
    'Daemon.vala',
    common_files
]

daemon_dependencies = [
    gee_dep,
    glib_dep,
    gio_dep,
    gobject_dep,
]

args = ''

if installer_backend == 'distinst'
    vala_files += ['DistinstBackend.vala']
    daemon_dependencies += [distinst_dep]
    args += '--define=DISTINST_BACKEND'
elif installer_backend == 'anaconda'
    vala_files += ['AnacondaBackend.vala']
    args += '--define=ANACONDA_BACKEND'
else
    error('No supported installer backend provided')
endif

systemdunitdir = systemd_dep.get_pkgconfig_variable('systemdsystemunitdir')

install_data(
    'io.elementary.InstallerDaemon.service',
    install_dir: systemdunitdir
)

install_data('io.elementary.InstallerDaemon.conf', install_dir : get_option('datadir') / 'dbus-1' / 'system.d')

install_data(
    'elementary-install',
    install_dir: get_option('bindir'),
    install_mode: 'rwxr-xr-x'
)

executable(meson.project_name() + '-daemon', vala_files,
           dependencies : daemon_dependencies,
           vala_args : args,
           install: true)
