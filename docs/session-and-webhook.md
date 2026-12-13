# Session recap and webhook

This one **Session** tab (the recap and the Discord webhook together) is **not in a normal window**. A script that wants them calls `window:AddSessionTabs()` **before** `window:Start()`. The recap itself (`window.recap:Note(kind, text)`) is always there.

## Session recap (top of the tab)

Shows how long the panel has been open and features have run, gains of tracked dashboard stats and errors. "Copy recap" copies it.

Add your own entries:

```lua
window.recap:Note("error", "Something your script wants to report")
```

## Discord webhook (below the recap, same tab)

**Off until the user pastes an address and switches it on.** Only Discord webhook addresses are accepted.

| When | |
|---|---|
| A session starts / everything stops | on by default |
| Any feature changes | off by default |
| An error happens (at most once a minute) | on by default |
| The stop timer finishes | on by default |
| Progress report every N minutes | off by default |

| Included | |
|---|---|
| Running features, session time, dashboard stats, gains | on by default |
| Server players, Job ID, username | off by default |

Every message says **why** it was sent. Messages cannot ping anyone. **Streamer mode** never sends the username or Job ID. The address is stored on the device only and cannot be set by a shared config code.

Keep a webhook address private: anyone who has it can post to that channel.
