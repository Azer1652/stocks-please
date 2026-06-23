class_name ExecutiveRes
extends Resource

@export var exec_name: String = ""
@export var title: String = ""                # "Chief Financial Officer"
@export var company: CompanyRes = null
@export var signature_image: Texture2D = null # the authoritative signature
@export var resigned_on_day: int = -1         # -1 = still employed; >0 = already resigned
