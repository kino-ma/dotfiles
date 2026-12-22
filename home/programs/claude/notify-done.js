#!/usr/bin/env osascript -l JavaScript

/* Setup AppleScript */
const app = Application.currentApplication();
app.includeStandardAdditions = true;

// This brings `$` variable into the scope
ObjC.import("Foundation");

/* Constants */
const DELEGATED_SUBAGENT_PREFIX = "thread:delegated-task:";

/* Read the latest session title recorded in the transcript. */
function readSessionTitle(transcriptPath) {
  if (!transcriptPath) return "";

  const quotedPath = `'${transcriptPath.replace(/'/g, "'\\''")}'`;
  const pattern = '\'"type":"custom-title"\'';
  let line;
  try {
    line = app.doShellScript(
      `/usr/bin/grep -F ${pattern} ${quotedPath} | /usr/bin/tail -n 1`
    );
  } catch (e) {
    return "";
  }

  try {
    const entry = JSON.parse(line);
    return typeof entry.customTitle === "string" ? entry.customTitle : "";
  } catch (e) {
    return "";
  }
}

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

  const title = readSessionTitle(data.transcript_path);
  if (title) {
    app.displayNotification(title, {
      withTitle: "Task completed",
      soundName: "Glass",
    });
  } else {
    app.displayNotification("Task completed", {
      soundName: "Glass",
    });
  }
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
