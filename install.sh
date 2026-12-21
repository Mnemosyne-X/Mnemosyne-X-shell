
#!/usr/bin/bash
set -Eeuo pipefail

export PATH="/usr/local/sbin:/usr/local/bin:/usr/bin:/usr/sbin:/bin:${PATH:-}"

PROJECT_ROOT="$(cd -- "$(/usr/bin/dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
export MNEMOSYNE_ROOT="$PROJECT_ROOT"

source "$PROJECT_ROOT/installer/core/common.sh"
source "$PROJECT_ROOT/installer/core/logging.sh"
source "$PROJECT_ROOT/installer/core/errors.sh"
source "$PROJECT_ROOT/installer/core/checks.sh"

source "$PROJECT_ROOT/installer/engines/package-manager.sh"

source "$PROJECT_ROOT/installer/stages/02-hardware.sh"
source "$PROJECT_ROOT/installer/stages/03-configuration.sh"
source "$PROJECT_ROOT/installer/stages/04-dependencies.sh"
source "$PROJECT_ROOT/installer/stages/06-deployment.sh"
source "$PROJECT_ROOT/installer/stages/07-local-bin.sh"
source "$PROJECT_ROOT/installer/stages/08-validation.sh"

trap 'handle_error "$?" "$LINENO" "$BASH_COMMAND"' ERR
trap 'handle_interrupt' INT TERM

MODE="dry-run"
SKIPPED_STAGES=()

show_help() {
    cat <<'EOF'
Mnemosyne-X Installer

Usage:
  ./install.sh --dry-run
  ./install.sh --apply
  ./install.sh --help

Options:
  --dry-run    Inspect the installation without applying changes.
  --apply      Explicitly authorize installation and deployment.
  --help       Display this help.
EOF
}

parse_arguments() {
    while (($#)); do
        case "$1" in
            --dry-run)
                MODE="dry-run"
                ;;
            --apply)
                MODE="apply"
                ;;
            -h|--help)
                show_help
                exit 0
                ;;
            *)
                log_error "Unknown argument: $1"
                show_help
                exit 2
                ;;
        esac
        shift
    done
}

run_installer() {
    parse_arguments "$@"

    log_section "MNEMOSYNE-X INSTALLER"
    log_info "Project: $MNEMOSYNE_ROOT"
    log_info "Execution mode: $MODE"

    run_preflight

    if [[ "$MODE" == "dry-run" ]]; then
        run_hardware_stage
        run_configuration_stage dry-run
        run_dependency_stage dry-run
        run_deployment_stage dry-run
        run_local_bin_stage dry-run

    else
        log_warning "Apply mode can modify packages and user configuration."
        read -r -p "Continue with Mnemosyne-X installation? [y/N] " answer

        case "$answer" in
            y|Y|yes|YES)
                ;;
            *)
                log_info "Installation cancelled."
                return 0
                ;;
        esac

        run_hardware_stage

        if run_dependency_stage normal; then
            :
        else
            result=$?

            if [[ "$result" -eq 3 ]]; then
                log_warning "Installation cancelled during dependency installation."
                log_info "No subsequent installation stages will run."
                SKIPPED_STAGES+=("Configuration" "Deployment" "Local-bin")
                run_validation_stage
                log_warning "Installation stopped with skipped stages."
                return 0
            fi

            return "$result"
        fi

        if run_configuration_stage normal; then
            :
        else
            result=$?

            if [[ "$result" -eq 3 ]]; then
                log_warning "Configuration adaptation cancelled."
                log_info "Deployment and local-bin installation will not run."
                SKIPPED_STAGES+=("Configuration adaptation" "Deployment" "Local-bin")
                run_validation_stage
                log_warning "Installation completed with skipped stages."
                return 0
            fi

            return "$result"
        fi

        if run_deployment_stage apply; then
            :
        else
            result=$?

            if [[ "$result" -eq 3 ]]; then
                log_warning "Installation cancelled during configuration deployment."
                log_info "Local-bin installation will not run."
                SKIPPED_STAGES+=("Configuration deployment" "Local-bin")
                run_validation_stage
                log_warning "Installation completed with skipped stages."
                return 0
            fi

            return "$result"
        fi

        if run_local_bin_stage normal; then
            :
        else
            result=$?

            if [[ "$result" -eq 3 ]]; then
                log_warning "Local-bin deployment skipped by user."
                SKIPPED_STAGES+=("Local-bin")
            else
                return "$result"
            fi
        fi
    fi

    run_validation_stage

    log_section "INSTALLATION SUMMARY"

    if ((${#SKIPPED_STAGES[@]})); then
        log_warning "Mnemosyne-X workflow completed with skipped stages:"
        printf '  - %s\n' "${SKIPPED_STAGES[@]}"
    else
        log_success "Mnemosyne-X installer workflow completed."
    fi
}

run_installer "$@"
