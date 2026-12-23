//! Minimal WASI-NN guest: load MobileNet v2 (OpenVINO IR), run one inference on a
//! pre-processed input tensor, print the top-5 class indices with scores.
//!
//! Expects a preopened `models/` directory containing `model.xml`, `model.bin`
//! and `tensor.bgr` (1x3x224x224, f32). Exits non-zero on any error.

use std::fs;
use std::process::ExitCode;

const MODELS_DIR: &str = "models";
const CLASSES: usize = 1001; // MobileNet v2 output: background + 1000 ImageNet classes

fn run() -> Result<(), String> {
    let xml = fs::read(format!("{MODELS_DIR}/model.xml"))
        .map_err(|e| format!("reading {MODELS_DIR}/model.xml: {e}"))?;
    let weights = fs::read(format!("{MODELS_DIR}/model.bin"))
        .map_err(|e| format!("reading {MODELS_DIR}/model.bin: {e}"))?;
    let tensor_data = fs::read(format!("{MODELS_DIR}/tensor.bgr"))
        .map_err(|e| format!("reading {MODELS_DIR}/tensor.bgr: {e}"))?;

    // SAFETY: the wasi-nn crate exposes the raw imports as `unsafe` functions; all
    // buffers passed below are valid for the duration of each call.
    unsafe {
        let graph = wasi_nn::load(
            &[&xml, &weights],
            wasi_nn::GRAPH_ENCODING_OPENVINO,
            wasi_nn::EXECUTION_TARGET_CPU,
        )
        .map_err(|e| format!("wasi_nn::load: {e}"))?;

        let context = wasi_nn::init_execution_context(graph)
            .map_err(|e| format!("wasi_nn::init_execution_context: {e}"))?;

        let tensor = wasi_nn::Tensor {
            dimensions: &[1, 3, 224, 224],
            r#type: wasi_nn::TENSOR_TYPE_F32,
            data: &tensor_data,
        };
        wasi_nn::set_input(context, 0, tensor)
            .map_err(|e| format!("wasi_nn::set_input: {e}"))?;

        wasi_nn::compute(context).map_err(|e| format!("wasi_nn::compute: {e}"))?;

        let mut output = vec![0f32; CLASSES];
        wasi_nn::get_output(
            context,
            0,
            output.as_mut_ptr() as *mut u8,
            (output.len() * std::mem::size_of::<f32>()) as u32,
        )
        .map_err(|e| format!("wasi_nn::get_output: {e}"))?;

        // The first output (index 0) is the background class; report class indices
        // without it (as Wasmtime's own example does), so index 0 = first ImageNet class.
        let mut scored: Vec<(usize, f32)> = output[1..].iter().copied().enumerate().collect();
        scored.sort_by(|a, b| b.1.total_cmp(&a.1));
        println!("Top-5 (class index, score):");
        for (idx, score) in scored.iter().take(5) {
            println!("  {idx}\t{score:.6}");
        }
    }
    Ok(())
}

fn main() -> ExitCode {
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(msg) => {
            eprintln!("error: {msg}");
            ExitCode::FAILURE
        }
    }
}
