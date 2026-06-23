class_name CompanyRes
extends Resource

@export var display_name: String = ""
@export var ticker: String = ""           # must match Registry exactly, e.g. "MICRO"
@export var logo: Texture2D = null
@export var sector: String = ""           # "BIO", "MID", "MACRO"
@export var registry_address: String = ""
@export var founded_year: int = 1990
