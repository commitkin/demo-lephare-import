# Monolog’s rotation change and Le Phare Import

[Commitkin](https://www.commitkin.com) ran one downstream test on [a historical demo PR](https://github.com/commitkin/demo-monolog/pull/1). Le Phare [reported](https://github.com/le-phare/import/issues/46) that an import stopped on the first log write after Monolog 3.13.0 shipped. This replay covers that write and the contents of the dated log file. It does not run an entire import.

## Revisions and scope

| Role | Demo | Original |
| --- | --- | --- |
| Parent | f38ca40c95f2d01302375b0f592a44bb09c07418 | [6583ea310d14](https://github.com/Seldaek/monolog/commit/6583ea310d1489dafc8dd217e758ea454f81bd83) |
| PR head | 6471b328f8f932492020830e7344dc33dfc74656 | [befe34f498b0](https://github.com/Seldaek/monolog/commit/befe34f498b042911f388b63bf75131cd3ecbce4) from [#2096](https://github.com/Seldaek/monolog/pull/2096) |
| Proposed merge | 2487f40530151e8baf1f75fc288ee2ca1d2e1840 | Same tree as the PR head |
| Consumer | bad7fcbb2a9f50148672b0ddfdecdf69713bdcab | [Import v2.4.4](https://github.com/le-phare/import/tree/8cf6fb8cf15e7dd6e66b0102aa5f008ba64d25a7) plus the regression test |
| Control | [trait.patch](trait.patch) | Only [the repaired trait](https://github.com/le-phare/import/blob/137399d70ad4bbeed37514b71b12a1214332176c/Handler/RotatingFileHandlerTrait.php) |

The producer snapshots are Git distribution exports. Monolog excludes its own tests and project metadata. Only the rotating handler differs between exports. The change moved the assignment of `$nextRotation` from the constructor into `setFilenameFormat()`. Import overrides that method and never set the property. The first call to `write()` read it before initialization.

[Le Phare #47](https://github.com/le-phare/import/pull/47) added the test alongside the fix in [3804d2d](https://github.com/le-phare/import/commit/3804d2d12fb3420a86ab721c26464eff59521094). We used its parent 8cf6fb8cf15e. The later db6823bfd14d already includes the fix. Every attempt includes the unchanged [test from 137399d](https://github.com/le-phare/import/blob/137399d70ad4bbeed37514b71b12a1214332176c/Tests/Handler/RotatingFileHandlerTest.php). We omitted upstream GitHub workflows, added demo tooling and reconstructed the ignored lock with `composer update --with monolog/monolog:3.12.1 --no-plugins --no-scripts`. Import’s original manifest and PHPUnit configuration are unchanged.

## Reproduce

Run `bash demo/replay.sh` on this evidence branch with Docker (Linux amd64), Git, curl, shasum and jq. The script builds PHP 8.4.28 with GD and ZIP, uses Composer 2.11.3 and PHPUnit 9.6.39, downloads the locked packages and runs Commitkin’s PHP adapter in fresh offline containers. File timestamps are normalized for repeatable ZIPs. The command in all runs is

```
vendor/bin/phpunit --filter testWritesToTheDatedFile$ Tests/Handler/RotatingFileHandlerTest.php
```

Both source builds take the locked version label 3.12.1 because Monolog versions come from tags. Compare the ZIP digests, installed handler hashes and dependency fingerprints in the [production comparison](evidence/commitkin.log) and the [local control](evidence/candidate-with-fix.log). The adapter checks the installed files against each ZIP, confirms PHPUnit loaded Monolog, and fingerprints the other 93 packages. The [separate release comparison](evidence/releases.log) installs the actual published distributions via Composer and checks all other lock entries. The released 3.13.0 includes further changes after #2096.
