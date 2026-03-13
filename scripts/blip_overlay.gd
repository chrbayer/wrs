extends Node2D

## Thin overlay drawn above patrol elements (z_index = 10).
## Delegates all drawing to main.gd so radar blips appear on top of
## stars, patrol routes, waypoints and fleet markers.

func _draw() -> void:
	get_parent().get_parent()._draw_fleet_blips_on(self)
