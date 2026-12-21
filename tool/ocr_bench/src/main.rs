use fast_image_resize::{FilterType, ResizeAlg, ResizeOptions, Resizer};
use image::{ImageFormat, RgbaImage};
use std::{
    io::{self, Cursor, Read},
    time::Instant,
};

fn png(image: &RgbaImage) -> usize {
    let mut out = Cursor::new(Vec::new());
    image.write_to(&mut out, ImageFormat::Png).unwrap();
    out.into_inner().len()
}

fn main() {
    let mut bytes = Vec::new();
    io::stdin().read_to_end(&mut bytes).unwrap();
    let mut resizer = Resizer::new();
    let opts = ResizeOptions::new().resize_alg(ResizeAlg::Convolution(FilterType::Bilinear));
    for i in 0..8 {
        let start = Instant::now();
        let src = image::load_from_memory(&bytes).unwrap().into_rgba8();
        let (w, h) = src.dimensions();
        let decode = start.elapsed();
        let mut n = 0;
        if h > 2 * w {
            let tile = (15 * w + 5) / 10;
            let step = tile - (3 * w + 5) / 10;
            let mut top = 0;
            loop {
                let part =
                    image::imageops::crop_imm(&src, 0, top.min(h - tile), w, tile).to_image();
                n += png(&part);
                if top + tile >= h {
                    break;
                }
                top += step;
            }
        }
        let tiles = start.elapsed();
        let scale = (640.0 / f64::from(w.max(h))).min(1.0);
        let mut dst = RgbaImage::new(
            (w as f64 * scale).round() as u32,
            (h as f64 * scale).round() as u32,
        );
        resizer.resize(&src, &mut dst, &opts).unwrap();
        n += png(&dst);
        let total = start.elapsed();
        println!(
            "{i} {w}x{h} decode_us={} tiles_us={} preview_us={} bytes={n}",
            decode.as_micros(),
            (tiles - decode).as_micros(),
            (total - tiles).as_micros()
        );
    }
}
