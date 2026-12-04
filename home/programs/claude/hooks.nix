{ pkgs, ... }:

let
  # `claude --worktree <name>` creates `.claude/worktrees/<name>` on a new
  # `feature/<name>` branch instead of Claude Code's default git behavior.
  # writeShellApplication wraps the script so git and jq are always on PATH.
  worktree-create = pkgs.writeShellApplication {
    name = "claude-worktree-create";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.git
      pkgs.jq
    ];
    text = builtins.readFile ./worktree-create.sh;
  };
in
{
  WorktreeCreate = [
    {
      hooks = [
        {
          type = "command";
          command = "${worktree-create}/bin/claude-worktree-create";
        }
      ];
    }
  ];

  PermissionRequest = [
    {
      matcher = "";
      hooks = [
        {
          type = "command";
          command = "osascript -l JavaScript ${./permission-hook.js} 3<&0 2>&1";
        }
      ];
    }
  ];

  Stop = [
    {
      hooks = [
        {
          type = "command";
          command = ''osascript -e 'display notification "Task completed" sound name "Glass"' '';
        }
      ];
    }
  ];
}
