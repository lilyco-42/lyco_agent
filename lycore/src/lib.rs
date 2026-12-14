//! lycore — lyco_agent 的 Rust 核心库
//!
//! Python 原型 (tools/runtime/lyv.py) 已验证的检索逻辑移植。原子化构建:
//!   - `pack::Lookup`: LVK 知识包 sqlite 检索 (intent 词典优先, FTS 兜底) — 对应 lyv.lookup
//!   - 后续原子单元: tokenizer (seg_zh 字级/ASCII 词级)、verifier cascade、tool executor
//!
//! 设计对齐 DESIGN.md: 检索证据 (切片+关键帧+OCR) 是产品核心, Rust 化为端侧 agent
//! 提供零依赖快速检索。

pub mod agent;
pub mod backend; // 硬件无关执行后端: CPU 恒可用兜底, NPU/GPU probe 后静默降级
pub mod capability; // P0: 能力层 (Capability Layer) 一等公民组件
pub mod choices; // 判定式脊: CLI 即选项集 → 编号候选 + 只回编号 + Rust 组装
pub mod cli_zh; // CLI 说明书的本地中文翻译 (零网络零模型): --help → 中文说明书 → 冷启动训练数据
#[cfg(feature = "learn")]
pub mod datagen; // P1: 训练语料生成 (answer-first / ToolGrad 式, 学习队列→SFT 语料)
pub mod executor;
pub mod help_parse; // v17 正解: `--help` 确定性解析成动作表 (提炼不该用神经网络)
pub mod jni_bridge; // Android APK 的 JNI 入口: parseHelp / manual / gate / version (不含模型)
pub mod lbrush; // 人机闭环采集器: 人先当模型, 每次成功调用 → (nl, cmd, exit_code) 金标准语料
#[cfg(feature = "learn")]
pub mod learn;
#[cfg(feature = "learn")]
pub mod learn_cli;
#[cfg(feature = "learn")]
pub mod lernen;
pub mod llamacpp; // LLM 后端：chat_tools schema 恒可用；HTTP backend 随 llm feature 编译
pub mod mpkg; // mpkg 记忆包格式层: content-id / 清单校验 / 包目录胶水
#[cfg(feature = "npu")]
pub mod npu_runtime; // P2: NPU 串行调度器 (租约+优先级队列+超时)
pub mod pack;
pub mod paramcheck; // T1 门第二道闸: 必需参数校验
pub mod project; // 项目目录扫描 + 启动脚本生成
pub mod rewrite;
pub mod router; // v13 路由器接线 (MVP 能力①): NL -> 命令 -> T1 分诊 -> brush
pub mod search; // agent 自主检索 + 检索结果学习进知识包
#[cfg(feature = "serve")]
pub mod serve;
pub mod skill; // P0: 技能描述符 { capabilities, risk, verifier, executor }
pub mod t1gate; // T1 执行门
pub mod tokens;
#[cfg(feature = "learn")]
pub mod toolrag; // P1: ToolRAG 语义召回层
pub mod tools_runtime;
pub mod trace; // agent 执行过程事件流 (ndjson)
pub mod verify;
#[cfg(feature = "vnn")]
pub mod vnn;
#[cfg(feature = "vnn")]
pub mod vnn_cnn;

/// 检索结果 — 对应 Python lyv.lookup 返回的 dict
#[derive(Debug, Clone, serde::Serialize)]
pub struct Evidence {
    pub retrieval: String,
    pub intent: String,
    pub command: Option<String>,
    pub t0: f64,
    pub t1: f64,
    pub frame: String,
    pub frame_t: f64,
    pub text: String,
    pub strong: Vec<String>,
    pub weak: Vec<String>,
    pub prereq: Vec<String>,
    pub ocr_conf: f64,
}
