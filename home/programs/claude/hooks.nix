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

  # Reject `git push` unless the destination branch starts with feature/,
  # fix/, docs/, or test/. This lives here rather than in an environment
  # specific dotfiles repository so the rule applies wherever `git push` is
  # available.
  guard-git-push = pkgs.writeShellApplication {
    name = "guard-git-push";
    runtimeInputs = [
      pkgs.jq
      pkgs.git
      pkgs.gnused
    ];
    text = builtins.readFile ./hooks/guard-git-push.sh;
  };

  guard-git-push-hook = {
    type = "command";
    command = "${guard-git-push}/bin/guard-git-push";
  };
in
{
  PreToolUse = [
    {
      matcher = "Bash";
      hooks = [ guard-git-push-hook ];
    }
    {
      # T3 Code's pull_request_create pushes the thread's branch through its
      # MCP server, not Bash, so match the MCP tool as well.
      matcher = "mcp__t3-code__pull_request_create";
      hooks = [ guard-git-push-hook ];
    }
  ];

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
