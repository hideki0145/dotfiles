#!/bin/bash
# Package: gh

package_name "gh"

setup_mise_tool "gh@latest"

has gh && gh completion -s zsh | tee ~/.zsh/completions/_gh >/dev/null

verify_command --format first_line gh --version || summary_warning "Failed to setup gh."

if has gh; then
  GH_EXTENSIONS=(
    "github/gh-actions-lock"
  )
  for repository in "${GH_EXTENSIONS[@]}"; do
    gh extension install --force "$repository"
    verify_command gh_extension_version "$repository" || summary_warning "Failed to setup $repository."
  done
fi

return 0
