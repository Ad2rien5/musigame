# Runtime architecture

The V16 controller compiles cached audio features into a versioned profile and a deterministic phase plan. The runtime schedules warnings against source time, resolves aim and risk, validates routes and exposes one geometry for rendering and collisions. Simulation and the batch lab share this compiler. See [current design and benchmark](MUSIC_RUN.md).

## Earlier implementation and reference material


```mermaid
flowchart TD
    File[Library or local audio] --> Worker[Decode and analyze]
    Worker --> Cache[(Versioned local chart)]
    Cache --> Events[Validate timeline]
    Events --> Schedule[Schedule by beat and phrase]
    Source[Audio source time] --> Beat[Tempo and energy]
    Beat --> Arena
    Schedule --> Arena
    Input[Movement and dash] --> Arena
    Arena --> History[15 second history]
    History --> Utility[Rank attacks]
    Utility --> Safety[Forecast routes]
    Safety --> Warning[Freeze launch positions]
    Warning --> Arena
    Arena --> UI[Render and feedback]
```

The audio source owns elapsed time. The arena advances at most 1/240 second per simulation step. A seek starts a fresh arena and skips elapsed launch times. The worker sends fractional progress, an error string or a decoded result. Only the main thread builds playback sources.

Automatic charts set `survival` and `director`. Each arena owns its history, shot arrays and collision state. Practice stores immutable launch copies per wave ID for comparisons. Steering and player-dependent hazards can still differ after launch. Manual JSON keeps authored patterns and uses the legacy steering manager. AI Lab retains the original steering sandbox.

Scoring keys include the content digest, chart version and difficulty. A new analysis version leaves old scores and caches in place. Local links never belong in the repository.
