# Debugging and testing

## Jsonnet debugging

Print a value to stderr while building with [`std.trace`](https://jsonnet.org/ref/stdlib.html#std-trace). The first
argument is printed, the second is returned:

```jsonnet
dashboards+: std.trace(std.toString(vars.addMixins), {}),
```

Or write an object to its own file. Add this at the end of `common-template.jsonnet` and look for `debug.yaml` in the
output:

```jsonnet
+ { debug: mixins }
```

Build with `--kubeaid-repo .`, or your change isn't used. See [Try a change](../README.md#try-a-change).

## Run the tests

CI runs these on every pull request that changes this directory, in
[`promtool.yml`](../../../.github/workflows/promtool.yml). To run them yourself, start in `build/kube-prometheus`.

### Settings check

```sh
bash tests/lint_vars_access.sh
```

It fails when `common-template.jsonnet` reads a `vars.<name>` that has no default, no guard (`std.get` or
`std.objectHas`) and no check in `validate.libsonnet`. It prints nothing when all is well.

### Unit tests

```sh
for version in libraries/*/; do
  jsonnet -J "${version}vendor" tests/addmixin_test.jsonnet
  jsonnet -J "${version}vendor" tests/validate_vars_test.jsonnet
done
```

### Build tests

```sh
bash e2e/run.sh
```

It builds every vars file in `e2e/vars/` with your working tree. To test a new setting, add a file there that uses it.

If one fails with `No such file or directory` under `/tmp`, run it again: `build.sh` sometimes reads a file before
`jsonnet` has written it.

### Alert rules

See [Test the rules](mixins.md#test-the-rules).

### Formatting

From the root of the repository:

```sh
./bin/lint-jsonnetfmt.sh
```

GitHub doesn't check this, so run it before you open a pull request. `jsonnetfmt -i <file>` fixes a file.
