extends Node2D

## Thin overlay drawn above StarSystem nodes (z_index = 5).
## Delegates all drawing to main.gd so patrol routes, waypoints and
## fleet markers appear on top of stars.

func _draw() -> void:
	PatrolController.draw_patrol_routes(self, get_parent().get_parent())
