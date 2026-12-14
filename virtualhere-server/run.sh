#!/usr/bin/with-contenv bashio
# shellcheck shell=bash
set -e

CONFIG_DIR="/config"
CONFIG_INI="${CONFIG_DIR}/config.ini"

SERVER_NAME="$(bashio::config 'server_name')"

# VirtualHere exposes every USB device on the host unless AllowedDevices is
# set, so refuse to start without an explicit allowlist.
ALLOWED_DEVICES=""
if bashio::config.has_value 'allowed_devices'; then
    # Strip whitespace: VirtualHere expects a bare comma-separated list.
    ALLOWED_DEVICES="$(bashio::config 'allowed_devices' | tr -d '[:space:]')"
fi
if [ -z "${ALLOWED_DEVICES}" ]; then
    bashio::exit.nok "No allowed_devices configured. Set allowed_devices to the USB device(s) to share (e.g. 46d/a87) - refusing to expose every device on the host."
fi
ALLOWED_LINE="AllowedDevices=${ALLOWED_DEVICES}"

# EasyFind is VirtualHere's relay service: it registers the server with
# VirtualHere's cloud and makes it reachable from the public internet by
# ID + PIN. This setup is LAN-only, so it is off unless explicitly enabled.
if bashio::config.true 'enable_easyfind'; then
    EASYFIND_LINE="DisableEasyFind=0"
else
    EASYFIND_LINE="DisableEasyFind=1"
fi

EXTRA_ARGS=""
if bashio::config.has_value 'extra_args'; then
    EXTRA_ARGS="$(bashio::config 'extra_args')"
fi

mkdir -p "${CONFIG_DIR}"

# Set KEY=VALUE in config.ini, replacing an existing line or appending one.
# Safe to edit here: this runs before vhusbd starts, so nothing has the file open.
set_ini_line() {
    local key="$1" line="$2"
    if grep -qE "^${key}=" "${CONFIG_INI}"; then
        sed -i "s|^${key}=.*|${line}|" "${CONFIG_INI}"
    else
        echo "${line}" >> "${CONFIG_INI}"
    fi
}

# VirtualHere rewrites config.ini itself to persist state (licence, client UI
# settings). Regenerating it on every start would silently discard those, so
# only seed it when it does not exist yet.
if [ ! -f "${CONFIG_INI}" ]; then
    bashio::log.info "No config.ini found - seeding ${CONFIG_INI}"
    cat > "${CONFIG_INI}" <<EOF
ServerName=${SERVER_NAME}
${ALLOWED_LINE}
${EASYFIND_LINE}
EOF
else
    bashio::log.info "Reusing existing ${CONFIG_INI} (VirtualHere manages this file)"

    # Enforce the allowlist and EasyFind state on every start, even on a
    # config.ini that VirtualHere wrote itself - the add-on options are the
    # source of truth, and VirtualHere re-adds EasyFind keys on its own.
    set_ini_line "AllowedDevices" "${ALLOWED_LINE}"
    set_ini_line "DisableEasyFind" "${EASYFIND_LINE}"
fi

bashio::log.info "Server name : ${SERVER_NAME}"
bashio::log.info "Allow list  : ${ALLOWED_DEVICES}"

bashio::log.info "Starting VirtualHere server on TCP 7575 ..."

# No -b: that daemonizes, and s6 needs the process in the foreground.
# shellcheck disable=SC2086
exec /usr/local/sbin/vhusbd -c "${CONFIG_INI}" ${EXTRA_ARGS}
