#!/bin/bash
# Utilities Script.

# Check OS.
os_name() {
  local os=""
  case "$(uname -s)" in
  Linux)
    if [ -f "/etc/os-release" ]; then
      os="$(
        source /etc/os-release
        printf "%s" "$ID"
      )"
    else
      os="linux"
    fi
    ;;
  Darwin)
    os="darwin"
    ;;
  *)
    os="$(uname -s | tr '[:upper:]' '[:lower:]')"
    ;;
  esac
  printf "%s" "$os"
}
os_version() {
  local version=""
  case "$(uname -s)" in
  Linux)
    if [ -f "/etc/os-release" ]; then
      version="$(
        source /etc/os-release
        printf "%s" "$VERSION_ID"
      )"
    fi
    ;;
  Darwin)
    version="$(sw_vers -productVersion)"
    ;;
  *) ;;
  esac
  printf "%s" "$version"
}
check_os_support_override() {
  case "${DOTFILES_ALLOW_UNSUPPORTED_OS:-false}" in
  true)
    return 0
    ;;
  *)
    return 1
    ;;
  esac
}
check_os_supported() {
  case "$(os_name)" in
  ubuntu | darwin)
    return 0
    ;;
  *)
    return 1
    ;;
  esac
}
ensure_os_support() {
  if check_os_supported; then
    return
  fi
  if check_os_support_override; then
    hint "Unsupported OS '$(os_name)' detected. Continue because DOTFILES_ALLOW_UNSUPPORTED_OS is set."
    return
  fi
  error "Unsupported OS: $(os_name). Set DOTFILES_ALLOW_UNSUPPORTED_OS=true to continue at your own risk."
}

# Ask for sudo password upfront.
# For reference, see: https://github.com/alrra/dotfiles/blob/main/src/os/utils.sh#L20
#                     https://gist.github.com/cowboy/3118588
ask_for_sudo_password() {
  sudo -v || error "sudo authentication failed."
  while true; do
    sudo -n true
    sleep 60
    kill -0 "$$" || exit
  done &>/dev/null &
}

# Check existence of the command.
has() {
  command -v "$1" >/dev/null 2>&1
}

# Print in color text.
# For reference, see: https://github.com/alrra/dotfiles/blob/main/src/os/utils.sh
print_in_color() {
  if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    printf "%b" "$(tput setaf "$2" 2>/dev/null)$1$(tput sgr0 2>/dev/null)"
  else
    printf "%b" "$1"
  fi
}
print_in_red() {
  print_in_color "$1" 1
}
print_in_green() {
  print_in_color "$1" 2
}
print_in_yellow() {
  print_in_color "$1" 3
}
print_in_blue() {
  print_in_color "$1" 4
}
print_in_magenta() {
  print_in_color "$1" 5
}
print_in_cyan() {
  print_in_color "$1" 6
}

# Display download message.
download() {
  print_in_blue "⬇ $1\n"
}
# Display title message.
title() {
  print_in_magenta "\n▶ $1\n"
}
# Display package name.
package_name() {
  print_in_cyan "\n***** $1 *****\n"
}
# Display result message.
result() {
  print_in_green "\n✔ $1\n"
}
# Display description message.
description() {
  print_in_green "$1\n"
}
# Display setup skip message.
skip() {
  print_in_yellow "‼ Skip $1 setup.\n"
}
# Display hint message.
hint() {
  print_in_yellow "✎ Hint: $1\n"
}
# Display warning message.
warning() {
  print_in_yellow "⚠ Warning: $1\n"
}

# Collect or display summary result message.
summary_result() {
  if ${DOTFILES_COLLECT_SUMMARY:-false}; then
    DOTFILES_SUMMARY_MESSAGES+=("result|$1")
  else
    result "$1"
  fi
}
# Collect or display summary description message.
summary_description() {
  if ${DOTFILES_COLLECT_SUMMARY:-false}; then
    DOTFILES_SUMMARY_MESSAGES+=("description|$1")
  else
    description "$1"
  fi
}
# Collect or display summary hint message.
summary_hint() {
  if ${DOTFILES_COLLECT_SUMMARY:-false}; then
    DOTFILES_SUMMARY_MESSAGES+=("hint|$1")
  else
    hint "$1"
  fi
}
# Collect or display summary warning message.
summary_warning() {
  if ${DOTFILES_COLLECT_SUMMARY:-false}; then
    DOTFILES_SUMMARY_MESSAGES+=("warning|$1")
  else
    warning "$1"
  fi
}
# Display summary messages.
print_summary() {
  if [ "${#DOTFILES_SUMMARY_MESSAGES[@]}" -eq 0 ]; then
    return
  fi

  title "Summary..."
  for entry in "${DOTFILES_SUMMARY_MESSAGES[@]}"; do
    message_type=${entry%%|*}
    message=${entry#*|}
    case "$message_type" in
    result)
      result "$message"
      ;;
    description)
      description "$message"
      ;;
    hint)
      hint "$message"
      ;;
    warning)
      warning "$message"
      ;;
    *) ;;
    esac
  done
}

# Display error message and returns exit code error.
error() {
  print_in_red "✖ Error: $1\n" >&2
  exit 1
}

# Check GitHub CLI.
check_gh_auth_status() {
  if ! has "gh" || ! gh auth status &>/dev/null; then
    return 1
  fi
  return 0
}
# Display the installed GitHub CLI extension version.
gh_extension_version() {
  gh extension list | grep "[[:space:]]$1[[:space:]]"
}
# Get GitHub repository.
get_github_repository() {
  if check_gh_auth_status; then
    gh api "$1"
  else
    curl -fsSL "https://api.github.com$1"
  fi
}
# Get the latest GitHub release version without a leading 'v'.
get_github_latest_version() {
  local repository="$1"
  local tag
  tag=$(get_github_repository "/repos/$repository/releases/latest" | sed -n 's/.*"tag_name":[[:space:]]*"\([^"]*\)".*/\1/p')
  [ -n "$tag" ] || return 1
  printf "%s" "${tag#v}"
}
# Store the latest GitHub release version in the named variable.
require_github_latest_version() {
  local repository="$1"
  local variable_name="$2"
  local version
  if ! version=$(get_github_latest_version "$repository"); then
    summary_hint "Failed to resolve the latest version of $repository. Skipped."
    return 1
  fi
  printf -v "$variable_name" "%s" "$version"
}
# Store the latest version returned as plain text by a URL in the named variable.
require_url_latest_version() {
  local url="$1"
  local variable_name="$2"
  local package="$3"
  local version
  version=$(curl -fsSL "$url") || version=""
  version=$(printf "%s" "$version" | tr -d ' \t\r\n')
  if [ -z "$version" ]; then
    summary_hint "Failed to resolve the latest version of $package. Skipped."
    return 1
  fi
  printf -v "$variable_name" "%s" "$version"
}
# Download a file or add a skip message to the summary.
download_file() {
  local url="$1"
  local output="$2"
  local description="$3"
  if ! curl -fsSL "$url" -o "$output"; then
    summary_hint "Failed to download $description. Skipped."
    return 1
  fi
}

# Install Python tools with uv.
uv_tool_install() {
  uv tool install "$@"
}

# Setup a global mise tool and its system dependencies.
setup_mise_tool() {
  local postinstall=""
  if [ "$1" = "--postinstall" ]; then
    postinstall="$2"
    shift 2
  fi
  local tool_spec="$1"
  local tool_name="${tool_spec%%@*}"
  shift

  if ! mise -C "$HOME" list --global "$tool_name" | grep -q "^${tool_name}[[:space:]]"; then
    if [ "$#" -gt 0 ]; then
      case "$DOTFILES_OS_NAME" in
      ubuntu)
        apt_install "$@"
        ;;
      darwin)
        brew_install "$@"
        ;;
      *) ;;
      esac
    fi
    mise -C "$HOME" use --global ${postinstall:+--postinstall "$postinstall"} "$tool_spec"
  fi
}

# Backup an existing file before creating a symbolic link.
link_file() {
  local source="$1"
  local target="$2"
  local backup
  mkdir -p "$(dirname "$target")"
  if [ -e "$target" ] && [ ! -L "$target" ]; then
    backup="$target.bak.$(date +%Y%m%d%H%M%S)"
    if [ -e "$backup" ] || [ -L "$backup" ]; then
      error "Backup already exists: '$backup'."
    fi
    mv "$target" "$backup" || error "Failed to backup '$target'."
    hint "Backed up existing '$target'."
  fi
  ln -snfv "$source" "$target" || error "Failed to link '$target'."
}

# Display the first line of standard input.
first_line() {
  head -n 1
}
# Display the first two lines of standard input.
first_two_lines() {
  head -n 2
}
# Verify a command and display its optionally formatted output.
verify_command() {
  local formatter=""
  local output
  if [ "${1:-}" = "--format" ]; then
    if [ "$#" -lt 3 ] || [ -z "$2" ]; then
      printf "Error: --format requires a formatter and a verification command.\n" >&2
      return 2
    fi
    formatter="$2"
    shift 2
  fi
  if [ "$#" -eq 0 ]; then
    printf "Error: verification command is required.\n" >&2
    return 2
  fi
  output=$("$@") || return $?
  if [ -n "$formatter" ]; then
    output=$("$formatter" <<<"$output") || return $?
  fi
  print_in_green "✔ $output\n"
}
