//! Plain C interface for the two Swift hosts. See native/Shared/Engine.h.
use crate::{Frame, Playback, Sample, Scene, Settings, Stroke};

#[repr(C)]
pub struct NCSettings {
    scene: u32,
    shuffle: u32,
    interval: u32,
    brightness: u32,
    speed: u32,
    fps: u32,
    black_after: u32,
}

impl From<Settings> for NCSettings {
    fn from(s: Settings) -> Self {
        Self {
            scene: s.scene as u32,
            shuffle: s.shuffle as u32,
            interval: s.interval,
            brightness: s.brightness,
            speed: s.speed,
            fps: s.fps,
            black_after: s.black_after,
        }
    }
}

impl From<NCSettings> for Settings {
    fn from(s: NCSettings) -> Self {
        Self {
            scene: scene(s.scene),
            shuffle: s.shuffle != 0,
            interval: s.interval,
            brightness: s.brightness,
            speed: s.speed,
            fps: s.fps,
            black_after: s.black_after,
        }
        .normalized()
    }
}

fn scene(index: u32) -> Scene {
    Scene::ALL.get(index as usize).copied().unwrap_or_default()
}

#[unsafe(no_mangle)]
pub extern "C" fn nc_defaults() -> NCSettings {
    Settings::default().into()
}

#[unsafe(no_mangle)]
pub extern "C" fn nc_normalize(s: NCSettings) -> NCSettings {
    Settings::from(s).into()
}

#[repr(C)]
pub struct NCText {
    bytes: *const u8,
    count: usize,
}

#[unsafe(no_mangle)]
pub extern "C" fn nc_scene_count() -> usize {
    Scene::ALL.len()
}

#[unsafe(no_mangle)]
pub extern "C" fn nc_scene_text(index: u32, description: bool) -> NCText {
    let scene = scene(index);
    let text = if description {
        scene.description()
    } else {
        scene.name()
    };
    NCText {
        bytes: text.as_ptr(),
        count: text.len(),
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn nc_create() -> *mut Frame {
    Box::into_raw(Box::new(Frame::default()))
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn nc_destroy(frame: *mut Frame) {
    // SAFETY: the host releases the unique nc_create handle once on deinit.
    unsafe { drop(Box::from_raw(frame)) }
}

#[repr(C)]
pub struct NCDrawing {
    strokes: *const Stroke,
    count: usize,
    brightness: f32,
    finished: bool,
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn nc_render(
    frame: *mut Frame,
    settings: NCSettings,
    width: u32,
    height: u32,
    seconds: f64,
    seed: u32,
    gallery: bool,
    start_selected: bool,
) -> NCDrawing {
    let s = Settings::from(settings);
    let sample = if gallery {
        Some(Sample {
            scene: s.scene,
            time: seconds,
            brightness: s.brightness as f32 / 100.,
            seed,
        })
    } else {
        Playback::new(s, seed, start_selected.then_some(s.scene)).sample(seconds)
    };
    let Some(sample) = sample else {
        return NCDrawing {
            strokes: std::ptr::null(),
            count: 0,
            brightness: 0.,
            finished: true,
        };
    };
    // SAFETY: a host owns one handle per surface and renders on the main thread.
    let strokes =
        unsafe { &mut *frame }.render(sample.scene, width, height, sample.time, sample.seed);
    NCDrawing {
        strokes: strokes.as_ptr(),
        count: strokes.len(),
        brightness: sample.brightness,
        finished: false,
    }
}
