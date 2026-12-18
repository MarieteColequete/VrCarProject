class_name Kerygma
extends RefCounted
## Wire encodings shared by public state and event declarations.
const FLOAT32 := "f32-le"
const FLOAT64 := "f64-le"
const INT32 := "i32-le"
const UINT32 := "u32-le"
const INT64 := "i64-le"
const BOOL := "bool"
const UTF8 := "utf8"
const BYTES := "bytes"
const JSON_DATA := "json"
const FORMATS := [FLOAT32, FLOAT64, INT32, UINT32, INT64, BOOL, UTF8, BYTES, JSON_DATA]

static func encode(format: String, value: Variant) -> Variant:
	var bytes := PackedByteArray()
	match format:
		FLOAT32, FLOAT64:
			if not (value is float or value is int) or not is_finite(value):
				return null
			if format == FLOAT32:
				if absf(value) > 3.402823466e38:
					return null
				bytes.resize(4)
				bytes.encode_float(0, value)
			else:
				bytes.resize(8)
				bytes.encode_double(0, value)
		INT32, UINT32, INT64:
			if not value is int:
				return null
			if format == INT64:
				bytes.resize(8)
				bytes.encode_s64(0, value)
			elif format == INT32 and value >= -2147483648 and value <= 2147483647:
				bytes.resize(4)
				bytes.encode_s32(0, value)
			elif format == UINT32 and value >= 0 and value <= 4294967295:
				bytes.resize(4)
				bytes.encode_u32(0, value)
			else:
				return null
		BOOL when value is bool:
			bytes.append(int(value))
		UTF8 when value is String or value is StringName:
			return String(value).to_utf8_buffer()
		BYTES when value is PackedByteArray:
			return value
		JSON_DATA when value is Dictionary or value is Array:
			return JSON.stringify(value).to_utf8_buffer()
		_:
			return null
	return bytes
