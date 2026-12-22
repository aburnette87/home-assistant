# Logging

[`integrations/logger.yaml`](../integrations/logger.yaml) sets what Home Assistant writes to its log. The **Logger** button in the left nav opens it (**Settings > System > Logs**).

## What gets logged

Warnings and errors, except the messages under `filters`. Each filter has a comment that says why its message is safe to hide.

The "custom integration ... has not been tested by Home Assistant" warnings can't be filtered. Home Assistant writes them before it loads Logger.

## Trace a problem

1. Open **Logger** and select the entry. It shows the logger name, how often it happened, when it first happened, and any traceback.
2. If that isn't enough, turn on debug logging. In **Tools > Actions**, run:

   ```yaml
   action: logger.set_level
   data:
     homeassistant.components.mqtt: debug
   ```

   Use `homeassistant.components.<name>` for a built-in integration, `custom_components.<name>` for a custom one, or a library's name, such as `plexapi`.
3. Reproduce the problem, then read the full log. The summary list only shows warnings and errors.
4. Set the level back to `warning`. A restart also resets it.

For an automation or script, check its **Traces** first.

## Hide a message

Fix the cause if you can. Filter a message only if it's harmless and can't be fixed here.

1. Copy the exact logger name from the log entry. A filter on `homeassistant.components` doesn't cover `homeassistant.components.mqtt`.
2. Add a regular expression under that name in `integrations/logger.yaml`, with a comment that says why. Match as much of the message as you can, so that new problems still show.
3. Deploy it and restart Home Assistant. Logger has no reload.

To see a hidden message again, remove its filter and restart.
