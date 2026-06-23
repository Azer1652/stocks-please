class_name ChartView
extends Control

var _prices: Array[float] = []

const CANDLE_WIDTH:  float = 8.0
const CANDLE_MARGIN: float = 2.0

func load_ticker(ticker: String) -> void:
	_prices = MarketSim.get_prices(ticker, 30)
	queue_redraw()

func _draw() -> void:
	if _prices.is_empty():
		return

	var w: float = size.x
	var h: float = size.y
	var mn: float = _prices.min()
	var mx: float = _prices.max()
	var price_range: float = max(mx - mn, 0.001)

	for i in _prices.size() - 1:
		var open_price: float  = _prices[i]
		var close_price: float = _prices[i + 1]
		var x: float = i * (CANDLE_WIDTH + CANDLE_MARGIN)

		# High y value = low price (screen coordinates are inverted)
		var open_y:  float = h - ((open_price  - mn) / price_range) * h
		var close_y: float = h - ((close_price - mn) / price_range) * h

		var color = Color(0.2, 0.9, 0.2) if close_price >= open_price else Color(0.9, 0.2, 0.2)
		var top_y:  float = min(open_y, close_y)
		var body_h: float = max(abs(close_y - open_y), 2.0)

		draw_rect(Rect2(x, top_y, CANDLE_WIDTH, body_h), color)
