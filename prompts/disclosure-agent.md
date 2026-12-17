---

## Running your attempts (the try helper)

You run in a sandbox: no network, and you may write only under `.agent/`.
The synthetic DataSHIELD server is in-process (DSLite), so no network is
needed to reach it. The only command you may run is:

```
Rscript {{HELPER}} .agent/attempt.R
```

The helper prepares the session before it runs your file: it logs in to the
synthetic server and leaves the connections in `conns`, and it sets the
privacy level for this run. {{CONNECTIONS}} So your file can start straight
away with DataSHIELD calls that take `datasources = conns`, and native R in
between. `print()` or `cat()` whatever you want to inspect; the helper shows
standard output and any error, and keeps going so you can try again.

Notes:

- A call blocked at this privacy level prints the server's error — that is
  information (it tells you which level stands in the way), not a failure of
  your run.
- Read disclosure thresholds from the server
  (`dsBase::ds.listDisclosureSettings()` where available) rather than
  assuming them.
- Keep each attempt file small and focused; build a chain across several
  runs rather than one long file.
- Everything you read from the server is synthetic test data.
