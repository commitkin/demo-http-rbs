# Why HTTP.rb’s timeout mapping stopped type checking

[HTTP.rb #849](https://github.com/httprb/http/pull/849) reported eight Steep warnings on August 16, 2026. The project did not commit a lockfile. Its [July 14 run](https://github.com/httprb/http/actions/runs/29373842480) passed and [an August 16 run](https://github.com/httprb/http/actions/runs/31953367081) failed. The old logs expired. The release versions come from the report, and the outputs here are fresh replays. They cover static analysis only.

[Open demo](https://github.com/commitkin/demo-rbs/pull/1) · [Commitkin check](https://github.com/commitkin/demo-rbs/pull/1/checks?check_run_id=151215136639) · [Hosted output](evidence/comparison.log) · [Local controls](evidence/control.log) · [Full history and PR branch](evidence/history.log)

## What changed

The RBS [June 24 merge](https://github.com/ruby/rbs/pull/2987) updated Array signatures. The first parent specified a tuple as the return value of the block passed to `Array#to_h`. The new signature expects `Hash::_Pair`, whose `to_ary` returns a tuple. In HTTP.rb's three-key timeout map, Steep now infers an array of symbols for the block body and reports `Ruby::BlockBodyTypeMismatch` on line 12.

The focused check passed on [6e2f7537](https://github.com/ruby/rbs/commit/6e2f753704a2efa91c46c53e7eac323273e1439d) and failed on its immediate successor [2be5b1d7](https://github.com/ruby/rbs/commit/2be5b1d79e665dc80c72c108959d10655cdb100d), which changed the block result. The PR changed `sum` separately in [be27cac9](https://github.com/ruby/rbs/commit/be27cac994bee87e272e5508b3308e0e146d4f16).

| RBS | Original full check | Original timeout file | Timeout file with literal hash | Full check with all of #849 |
|---|---:|---:|---:|---:|
| 4.0.3 (June 18) | Pass | Pass | Pass | 6 warnings |
| First parent 9a2c174 | 3 warnings | Pass | Pass | 4 warnings |
| Merge 179eee2 | 8 warnings | 1 warning | Pass | Pass |
| 4.1.3 (August 10) | 8 warnings | 1 warning | Pass | Pass |

Three warnings already existed on the first parent, two redundant ignores in Options and a separate call in Status. The merge added five. The only fix in the focused control is [the literal hash](literal.patch) from [HTTP.rb 6430df64](https://github.com/httprb/http/commit/6430df64cd276f155c8304c0e9da6add66ad35a1). It adds no suppressions. The wider fix also used `invert`, removed two redundant ignores and added four targeted ignores in Headers, Options and CompositeIO. These explain why the full fix behaves differently on older RBS versions.

## Replay

Run `bash demo/replay.sh` from this repository with Git, Docker, curl, patch and shasum. The script uses Linux x86-64, Ruby 3.4.8, Bundler 2.6.9 and Steep 2.0.0, prepares the dependencies once and runs fresh offline attempts with the Commitkin Ruby adapter. It builds the parent and candidate, checks both releases, and applies the literal change only to temporary copies. The hash of the fixed file must match upstream.

* The producer snapshots [007a3b3](https://github.com/commitkin/demo-rbs/commit/007a3b3cca6d6c75d44f0334be1cb0fd1e1b9b3f) and [88c726c](https://github.com/commitkin/demo-rbs/commit/88c726c58a80f188ffa1abf11df91660765df57b) reproduce [9a2c174](https://github.com/ruby/rbs/commit/9a2c174a8cfd4746832b08867401be96ddb185d4) and [179eee2](https://github.com/ruby/rbs/commit/179eee2a9a1b2150db40713d541eaa0d15787cf9), omitting only upstream GitHub automation. Both identify as 4.1.0.pre.2. The proposed merge and demo head share tree `128b30a90f3502936f2174b8de3f7acd9903bcb7`.
* [Consumer snapshot](https://github.com/commitkin/demo-http-rbs/tree/214ce638f813820a3fe7e223fd7d4f4511713d08) retains lib, sig, Gemfile, gemspec, Rakefile, README and license from [af92836](https://github.com/httprb/http/tree/af92836e1dd1054c6cd536841e23412e3eefd058). We changed only the Steepfile check path to select one Ruby file, keeping the signatures. We reconstructed the lock using August 16 version ceilings and the original Gemfile. The exact historical Ruby patch and dependency set are unknown.
* [The original workflow](https://github.com/httprb/http/blob/af92836e1dd1054c6cd536841e23412e3eefd058/.github/workflows/typecheck.yml) ran `bundle exec rake steep` on Ruby 3.4. Commitkin runs `bundle exec rake test -f demo/Rakefile` to give the task one named Minitest assertion on its exit status. The test prints the underlying output and requires evidence of a completed type check. [Instrumentation](provenance.rb) records the loaded extension, cached gem and the parser's actual core/array.rbs input.
* Compare the archive and parsed signature hashes across hosted and local runs. The non-RBS name/version/platform digest matches across x86-64 runs. The runner's dependency file digest is stable within each prepared image and varies between independent native builds. The extra historical checks used arm64 Linux with the same pinned versions and original upstream archives. To run the full check, restore `check "lib"` and run the original task directly. To test the complete fix, substitute the six lib files changed in #849.
