extends Node

var _rng := RandomNumberGenerator.new()
var _price_series: Dictionary = {}

func initialize(new_seed: int) -> void:
	_rng.seed = new_seed

func get_prices(ticker: String, count: int = 30) -> Array[float]:
	if ticker not in _price_series:
		_generate_series(ticker, count)
	var series: Array[float] = _price_series[ticker]
	return series

func _generate_series(ticker: String, count: int) -> void:
	var series: Array[float] = []
	var price = _rng.randf_range(10.0, 200.0)
	for i in count:
		price += _rng.randf_range(-price * 0.03, price * 0.03)
		series.append(max(0.01, price))
	_price_series[ticker] = series

func resolve_public_trade(order: Dictionary) -> Dictionary:
	var variance = _rng.randf_range(-0.05, 0.05)
	return {
		"pl": order.get("position_size", 0.0) * variance,
		"is_insider": false,
		"order_type": order.get("order_type", "LONG")
	}
