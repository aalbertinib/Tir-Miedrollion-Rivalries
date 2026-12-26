from PIL import Image, ImageDraw, ImageFont
ORANGE = (230, 120, 20, 255)
FONT = "assets/fonts/AlegreyaSans-Bold.ttf"
icon = Image.open("icon.png").convert("RGBA")

def ribbon(img, size):
	d = ImageDraw.Draw(img)
	h = int(size * 0.26)
	y = int(size * 0.64)
	d.rectangle([0, y, size, y + h], fill=ORANGE)
	f = ImageFont.truetype(FONT, int(h * 0.8))
	d.text((size / 2, y + h / 2), "DEBUG", font=f, fill="white", anchor="mm")

main = Image.new("RGBA", (192, 192), (0, 0, 0, 0))
main.alpha_composite(icon.resize((192, 192), Image.LANCZOS))
ribbon(main, 192)
main.save("assets/android_debug/main_192.png")

fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
fg.alpha_composite(icon.resize((260, 260), Image.LANCZOS), (86, 86))
d = ImageDraw.Draw(fg)
f = ImageFont.truetype(FONT, 56)
d.rectangle([86, 300, 346, 366], fill=ORANGE)
d.text((216, 333), "DEBUG", font=f, fill="white", anchor="mm")
fg.save("assets/android_debug/adaptive_fg_432.png")
Image.new("RGBA", (432, 432), (60, 30, 5, 255)).save("assets/android_debug/adaptive_bg_432.png")
