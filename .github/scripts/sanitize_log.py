#!/usr/bin/env python3
"""对 CI 构建日志做脱敏，并提取关键错误行。

日志中可能包含 dart-define 配置（仓库 Secret IOS_BUILD_CONFIG_JSON 的值），
公开仓库的 Actions 日志任何人都可见，因此打印/上传前必须先脱敏。
"""

import argparse
import json
import os
import re
import sys

# 判断一行是否是"关键错误"行（xcodebuild / swiftc / clang / Flutter 脚本阶段）。
ERROR_KEYWORDS = (
    'error:',
    'Error:',
    'fatal error',
    'BUILD FAILED',
    'The following build commands failed',
    'Failed to resolve',
    'Could not resolve',
    'No such module',
    'Undefined symbols',
    'Command PhaseScriptExecution failed',
    'Command CompileSwift failed',
    'Command SwiftCompile failed',
    'xcodebuild: error',
    'unable to resolve',
    'Failed to build',
)

URL_RE = re.compile(r'(?:https?|wss?|rtmp|rtmps|rtsp)://[^\s"\'<>]+', re.IGNORECASE)
DART_DEFINE_RE = re.compile(r'((?:--dart-define(?:-from-file)?|DART_DEFINES)(?:=|\s+))[^\s"\']+')
CONFIG_ASSIGN_RE = re.compile(
    r'\b([A-Z][A-Z0-9_]*(?:URL|PREFIX))\s*=\s*[^\s"\'\\]+'
)


def load_secret_values():
    """从环境变量 IOS_BUILD_CONFIG_JSON 中取出所有配置值。"""
    raw = os.environ.get('IOS_BUILD_CONFIG_JSON', '')
    if not raw.strip():
        return []
    try:
        config = json.loads(raw)
    except ValueError:
        return []
    if not isinstance(config, dict):
        return []
    values = {
        value.strip()
        for value in config.values()
        if isinstance(value, str) and len(value.strip()) >= 3
    }
    # 长的先替换，避免短值是长值子串时残留片段。
    return sorted(values, key=len, reverse=True)


def sanitize(text, secrets):
    for value in secrets:
        text = text.replace(value, '***')
    text = URL_RE.sub('***', text)
    text = DART_DEFINE_RE.sub(r'\1***', text)
    text = CONFIG_ASSIGN_RE.sub(r'\1=***', text)
    return text


def extract_errors(lines, context=3, max_lines=400):
    """返回错误行及其上下文；去重并保持原顺序。"""
    picked = set()
    for index, line in enumerate(lines):
        if any(keyword in line for keyword in ERROR_KEYWORDS):
            start = max(0, index - context)
            end = min(len(lines), index + context + 1)
            picked.update(range(start, end))
    if not picked:
        return []
    result = []
    last = -2
    for index in sorted(picked):
        if index > last + 1:
            result.append('...')
        result.append(lines[index])
        last = index
        if len(result) >= max_lines:
            result.append(f'...（已截断，完整日志见 artifact）')
            break
    return result


def escape_workflow_command(message):
    return message.replace('%', '%25').replace('\r', '%0D').replace('\n', '%0A')


def annotate_errors(lines, limit=10):
    """把关键错误作为 ::error:: 注解输出，便于在 Actions 页面与 API 中直接看到。"""
    seen = set()
    count = 0
    for line in lines:
        text = line.strip()
        if not text or not any(keyword in text for keyword in ERROR_KEYWORDS):
            continue
        if text in seen:
            continue
        seen.add(text)
        print(f'::error::{escape_workflow_command(text[:500])}')
        count += 1
        if count >= limit:
            break


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--input', required=True)
    parser.add_argument('--output', required=True)
    parser.add_argument('--print-errors', action='store_true')
    parser.add_argument('--annotate', action='store_true')
    parser.add_argument('--title', default='构建日志关键错误')
    args = parser.parse_args()

    with open(args.input, 'r', encoding='utf-8', errors='replace') as handle:
        raw = handle.read()

    safe = sanitize(raw, load_secret_values())
    with open(args.output, 'w', encoding='utf-8') as handle:
        handle.write(safe)

    lines = safe.splitlines()
    if args.annotate:
        annotate_errors(lines)
    if not args.print_errors:
        return

    errors = extract_errors(lines)
    if not errors:
        print(f'::group::{args.title}（未匹配到错误关键词，输出日志末尾 150 行）')
        print('\n'.join(lines[-150:]))
        print('::endgroup::')
        return
    print(f'::group::{args.title}')
    print('\n'.join(errors))
    print('::endgroup::')


if __name__ == '__main__':
    sys.exit(main())
