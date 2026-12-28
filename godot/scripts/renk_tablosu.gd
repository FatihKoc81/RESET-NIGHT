extends RefCounted
## Son renk düzeltmesi (tools/harita/renk.py): ton eğrisinden sonra uygulanan 48'lik 3B tablo.
## Gölgeler serin, ışıklar sıcak kalır; AgX eğrisinin pembeye çektiği alevler turuncuya döner.

const N := 48
static var _tablo: ImageTexture3D

static func al() -> ImageTexture3D:
	if _tablo != null:
		return _tablo
	var doku := load("res://assets/gercek/harita/renk_tablosu.png") as Texture2D
	if doku == null:
		return null
	var serit := doku.get_image()
	if serit.is_compressed():
		serit.decompress()
	serit.convert(Image.FORMAT_RGB8)
	var dilimler: Array[Image] = []
	for b in range(N):
		dilimler.append(serit.get_region(Rect2i(b * N, 0, N, N)))
	_tablo = ImageTexture3D.new()
	_tablo.create(Image.FORMAT_RGB8, N, N, N, false, dilimler)
	return _tablo
