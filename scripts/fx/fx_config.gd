extends Resource
## Fx sandbox (S45): presentation tuning as data — edit data/fx/fx_config.tres,
## not the FX code. Counts, shake, and volume knobs the playtest tunes.

## Explosion particles (per blast, one-shot bursts).
@export var spark_count := 40
@export var smoke_count := 14
@export var debris_count := 16
## Shockwave ring: seconds from launch to full size.
@export var ring_duration := 0.28
## Muzzle flash + recoil: pivot kick in radians at full charge.
@export var recoil_radians := 0.18

## Camera shake: trauma added per meter of blast radius, max rotation offset
## in radians, and the exponential decay rate per second.
@export var shake_per_radius := 0.12
@export var shake_max_offset := 0.055
@export var shake_decay := 3.5

## SFX master volume, linear 0..1.
@export_range(0.0, 1.0) var sfx_volume := 0.7
