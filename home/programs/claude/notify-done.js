#!/usr/bin/env osascript -l JavaScript

/* Setup AppleScript */
const app = Application.currentApplication();
app.includeStandardAdditions = true;

// This brings `$` variable into the scope
ObjC.import("Foundation");

/* Constants */
const DELEGATED_SUBAGENT_PREFIX = "thread:delegated-task:";

/* Main function */
function main() {
  const environment = $.NSProcessInfo.processInfo.environment.js;
  const threadId = "T3CODE_THREAD_ID" in environment
    ? environment.T3CODE_THREAD_ID.js
    : "";

  // T3 Code's delegated subagents run in child threads (separate Claude
  // sessions), and their Stop hooks fire too. Skip them.
  if (threadId.startsWith(DELEGATED_SUBAGENT_PREFIX)) {
    return;
  }

  // Use FD 3 instead of stdin because AppleScript closes stdin.
  // See: https://stackoverflow.com/a/18732806
  const stdinText = app.doShellScript("cat <&3");
  let data;
  try {
    data = JSON.parse(stdinText);
  } catch (e) {
    data = {};
  }

  // Also skip SubagentStop events and inputs carrying an agent_id.
  const hookEventName = data.hook_event_name ?? "Stop";
  if (hookEventName !== "Stop" || (data.agent_id ?? "") !== "") {
    return;
  }

  app.displayNotification("Task completed", {
    soundName: "Glass",
  });
}

try {
  main();
} catch (e) {
  console.log(JSON.stringify({
    hookSpecificOutput: {
      hookEventName: "Stop",
      reason: `An error occurred while notifying task completion: ${e}`,
    },
  }));
}
