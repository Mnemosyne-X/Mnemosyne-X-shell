
#!/usr/bin/bash

run_configuration_stage() {
    local mode="${1:-normal}"

    log_section "CONFIGURATION ADAPTATION"

    case "$mode" in
        dry-run)
            log_info "Configuration adaptation skipped."
            log_info "Interactive configurators are not executed in dry-run mode."
            return 0
            ;;
        normal)
            ;;
        *)
            log_error "Unknown configuration stage mode: $mode"
            return 2
            ;;
    esac

    local monitor_configurator="$MNEMOSYNE_ROOT/scripts/configure-monitor.py"
    local temperature_configurator="$MNEMOSYNE_ROOT/scripts/configure-temperature.py"

    if [[ ! -f "$monitor_configurator" || ! -f "$temperature_configurator" ]]; then
        log_error "A configuration script is missing."
        return 1
    fi

    log_info "Starting monitor configuration."
    local status=0

    if python3 "$monitor_configurator"; then
        log_success "Monitor configuration completed."
    else
        status=$?

        if [[ "$status" -eq 2 ]]; then
            log_warning "Monitor configuration cancelled by user."
            return 3
        fi

        log_error "Monitor configuration failed with status $status."
        return "$status"
    fi

    log_info "Starting temperature sensor configuration."
    if python3 "$temperature_configurator"; then
        log_success "Temperature configuration completed."
    else
        status=$?
        log_error "Temperature configuration failed with status $status."
        return "$status"
    fi

    log_success "Temperature configuration completed."
}
