{ pkgs, ... }:

{
  hooks = import ./hooks.nix { inherit pkgs; };

  worktree.baseRef = "head";

  statusLine = {
    type = "command";
    command = "bash ${./statusline-command.sh}";
  };

  permissions = {
    allow = [
      "WebSearch"
      "WebFetch(domain:docs.anthropic.com)"
      "WebFetch(domain:github.com)"

      "Bash(git diff *)"
      "Bash(git fetch *)"
      "Bash(git log *)"
      "Bash(git ls-tree *)"
      "Bash(git show *)"
      "Bash(git status *)"

      "Bash(nix build *)"
      "Bash(nix eval *)"

      "Bash(javap *)"

      "Bash(command -v)"
      "Bash(python3 -m json.tool)"

      "Read(//tmp/**)"
    ];
    deny = [
      "Bash(brew *)"
      "Bash(pip *)"
    ];
  };
}
