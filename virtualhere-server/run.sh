#!/usr/bin/with-contenv bashio
# shellcheck shell=bash
set -e

CONFIG_DIR="/config"
CONFIG_INI="${CONFIG_DIR}/config.ini"

# Devices Home Assistant itself depends on. If any of these are ever missing
# from IgnoredDevices we warn loudly rather than silently exposing them.
CRITICAL_IGNORES=("10c4/ea60" "18d1/9302" "1a6e/*")

SERVER_NAME="$(bashio::config 'server_name')"
IGNORED_DEVICES="$(bashio::config 'ignored_devices')"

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

# VirtualHere rewrites config.ini itself to persist state (licence, devices you
# ignore from the client UI). Regenerating it on every start would silently
# discard those, so only seed it when it does not exist yet.
if [ ! -f "${CONFIG_INI}" ]; then
    bashio::log.info "No config.ini found - seeding ${CONFIG_INI}"
    cat > "${CONFIG_INI}" <<EOF
ServerName=${SERVER_NAME}
IgnoredDevices=${IGNORED_DEVICES}
${EASYFIND_LINE}
EOF
else
    bashio::log.info "Reusing existing ${CONFIG_INI} (VirtualHere manages this file)"

    # Enforce the EasyFind state on every start, even on a config.ini that
    # VirtualHere wrote itself - it re-adds EasyFind keys on its own. Safe to
    # edit here: this runs before vhusbd starts, so nothing has the file open.
    if grep -qE '^DisableEasyFind=' "${CONFIG_INI}"; then
        sed -i "s|^DisableEasyFind=.*|${EASYFIND_LINE}|" "${CONFIG_INI}"
    else
        echo "${EASYFIND_LINE}" >> "${CONFIG_INI}"
    fi
fi

CURRENT_IGNORES="$(grep -E '^IgnoredDevices=' "${CONFIG_INI}" 2>/dev/null || true)"
bashio::log.info "Server name : ${SERVER_NAME}"
bashio::log.info "Ignore list : ${CURRENT_IGNORES:-<none>}"

for dev in "${CRITICAL_IGNORES[@]}"; do
    if [[ "${CURRENT_IGNORES}" != *"${dev}"* ]]; then
        bashio::log.warning "'${dev}' is NOT in IgnoredDevices - a client could"
        bashio::log.warning "claim it and break Home Assistant. Check config.ini."
    fi
done

bashio::log.info "Starting VirtualHere server on TCP 7575 ..."

# No -b: that daemonizes, and s6 needs the process in the foreground.
# shellcheck disable=SC2086
exec /usr/local/sbin/vhusbd -c "${CONFIG_INI}" ${EXTRA_ARGS}
