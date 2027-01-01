# Glossary

Plain-language term map: the word users see, the internal term, and a one-line explanation. Every user-facing feature keeps this current.

| Users see | Internal term | Meaning |
|---|---|---|
| Plan | plan | A list of exercises with their sets, for one kind of training day |
| Folder | folder | Groups plans, for example all days of one split |
| Full body; Upper and lower body; Push, pull, legs | starter plan | Ready-made plans to start with; everything in them can be changed |
| Archive | archived plan | Plans you don't use now but want to keep |
| Training now | current folder | The one folder you train at the moment; its plans show up on the first page |
| Next in … | next plan | The plan that comes after the one you trained last, in the order of your folder |
| Not finished yet | running workout | A workout with sets that you have not ended; you can continue it or finish it here |
| Past workouts | history | Everything you trained, by day, with cardio in between |
| Bin | `deleted_utc_ms` | Deleted things, which can be brought back for 4 weeks |
| Really trained | trained balance | The sets you did in the last 7 or 14 days, from any plan, counted for each muscle |
| My limits | `muscle_limits` | From how many sets a week a muscle has enough, and above how many it is a lot |
| Maybe too much | `TooMuch` | A hint: a muscle gets a lot of sets and an exercise for it gets weaker. No diagnosis |
| Lighter week | `lighter_week` | 7 days with about half the sets for one muscle, with the same weight; no plan changes |
| Set | set | One round of an exercise: a weight and how often you lifted it |
| Rest | running rest | The time between two sets; the app counts it down and gives a signal at the end |
| Warm-up | warm-up | A lighter set before the first heavy one; not counted |
| Goal | goal (`SetGoals`) | What the plan asks for in a set; it can be the same in every set or differ from set to set |
| Max strength | training type | Sets of 1 to 6 repetitions with a lot of weight |
| Muscle building | training type | Sets of 7 to 20 repetitions |
| Endurance | training type | Sets of 21 or more repetitions; not the same as Cardio |
| Cardio | cardio entry | Running, cycling and the like, logged as one simple entry |
| Estimated max | estimated maximum | What you could probably lift once, worked out from weight and repetitions |
| Trend line | trend | A straight line worked out from the dots of a chart; it is no workout itself |
| Careful with | `careful_with`, `BodyRegion` | A part of the body the user says hurts; for exercises that use it the app suggests nothing more until the user takes it back |
| Body weight | measurement of `weight` | What you weigh, entered whenever you like under Progress, My body |
| Body part | `body_part` | Anything measured on the body: weight, body fat, muscle mass, waist, upper arm, or one the user adds, in cm |
| Share | `SharedPlans` | Give a plan or a folder to a friend as a file ([`SHARE_FORMAT.md`](SHARE_FORMAT.md)); workouts, notes and body data are never in it |
| Save as a file | export | Everything you stored in one file that other programs can read; the app itself can’t read it back in |
| Main muscle | primary muscle | The muscle an exercise trains most |
| Helping muscle | secondary muscle | A muscle that clearly works along |
| Light | light muscle | A muscle that works along only a little |
| not checked yet | check state `not_checked` | The muscles of this exercise come from the exercise list and were not compared with studies yet |
| guess | check state `guess` | A kind of a checked exercise that took over its muscles |
| My own exercise | own exercise | An exercise the user added; its muscles are the user's choice |
| My AI | MCP client | An AI program of your choice that you allow to see parts of the app |
| Nextcloud | `BackupPlaceKind.nextcloud`, `NextcloudAccess` | An online storage that the user or somebody they chose runs; one of the two places for the backup |
| Connect, Sign in | Login flow v2, app password | The user agrees in the browser, and their Nextcloud gives the app a password of its own, which they can take back there |
| Look | theme mode | Light, dark, or the same as the phone |
