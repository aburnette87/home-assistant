# Recorder

The recorder database holds history and the Activity page's entries. It's part of every full backup. [`integrations/recorder.yaml`](../integrations/recorder.yaml) lists the entities it leaves out because they write far more than they're worth. Anything not listed is recorded for 10 days.

An excluded entity still works everywhere, automations included. It only loses its history and its entries on the Activity page. To hide an entity from Activity but keep its history, see [logging.md](logging.md#hide-an-entity-from-activity).

## Stop recording an entity

1. Find the busiest entities: **Settings > System > Storage** shows the database size per entity.
2. Check that nothing needs the entity's history, such as a history graph in `dashboards/`.
3. Add the entity under `entities` in `integrations/recorder.yaml`, with a comment that says why.
4. Deploy it and restart Home Assistant. Recorder has no reload.

To record it again, remove its line and restart.

## Shrink the database

Rows already recorded are removed by the nightly purge within 10 days. The file itself shrinks at the monthly repack, on the second Sunday.

To do both now, run these in **Tools > Actions**. Purged history can't be recovered.

1. `recorder.purge_entities` for the entity, with `keep_days: 0`.
2. `recorder.purge` with `repack: true`.
