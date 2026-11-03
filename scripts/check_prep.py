#!/usr/bin/env python3
"""Kit integrity and synthetic reference arithmetic; NOT application tests."""
from datetime import date, datetime, timedelta
from decimal import Decimal
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
MONEY = re.compile(r"^-?(0|[1-9][0-9]{0,17})\.[0-9]{2}$")
REQUIRED = [
    'AGENTS.md', 'README.md', 'backend/AGENTS.md', 'mobile/AGENTS.md',
    'docs/PRODUCT.md', 'docs/REQUIREMENTS.md', 'docs/ARCHITECTURE.md',
    'docs/FINANCIAL_RULES.md', 'docs/AI_POLICY.md', 'docs/SECURITY.md',
    'docs/DECISIONS.md', 'docs/API.md', 'docs/IMPLEMENTATION_PLAN.md',
    'docs/QUALITY.md', 'docs/AGENT_WORKFLOW.md', 'docs/STATUS.md', 'docs/SOURCES.md',
    'prompts/START.md', 'prompts/TASK.md', 'prompts/REVIEW.md',
    'contracts/transaction-draft.schema.json', 'contracts/examples/freelance-draft.json',
    'tests/fixtures/financial_cases.json', 'tests/fixtures/nlp_cases.json',
    'compose.yaml', '.env.example', '.gitignore', '.editorconfig',
    '.github/workflows/preparation.yml', 'scripts/check_prep.py',
    'docs/UX_SPEC.md', 'docs/TEAM_WORKFLOW.md', 'docs/RESEARCH_PROTOCOL.md',
    'docs/RUNBOOK.md', 'contracts/openapi-v0.2.json',
    'contracts/examples/delivery-v0.2.json', 'scripts/check_delivery_contract.py',
]


def require(condition, message):
    if not condition:
        raise ValueError(message)


def money(value):
    require(isinstance(value, str) and bool(MONEY.fullmatch(value)),
            f'Invalid canonical money: {value!r}')
    return Decimal(value)


def timestamp(value):
    result = datetime.fromisoformat(value)
    require(result.tzinfo is not None, f'Missing timestamp offset: {value}')
    return result


def check_private_env(root, workspace=False):
    """Allow a local .env only explicitly, ignored AND absent from Git's index."""
    if not (root / '.env').exists():
        return
    require(workspace, 'Private .env must not be bundled (use --workspace for local checks)')
    ignored = subprocess.run(
        ['git', 'check-ignore', '--quiet', '--no-index', '.env'], cwd=root,
        capture_output=True, check=False,
    )
    indexed = subprocess.run(
        ['git', 'ls-files', '--error-unmatch', '--', '.env'], cwd=root,
        capture_output=True, check=False,
    )
    require(ignored.returncode == 0 and indexed.returncode == 1,
            'Workspace .env must be Git-ignored and untracked; contents were not read')


def resolve_local_link(path, target, root):
    target = target.strip()
    if target.startswith('<') and target.endswith('>'):
        target = target[1:-1]
    if re.match(r'^[a-zA-Z][a-zA-Z0-9+.-]*:', target) or target.startswith('#'):
        return None
    target = target.split('#', 1)[0]
    resolved = (path.parent / target).resolve()
    require(resolved.is_relative_to(root), f'Link outside kit: {target}')
    require(resolved.exists(), f'Broken link: {path}: {target}')
    return resolved


def check_files(workspace=False):
    for rel in REQUIRED:
        require((ROOT / rel).is_file(), f'Missing file: {rel}')
    paths = list(source_files())
    for path in (p for p in paths if p.suffix == '.md'):
        text = path.read_text(encoding='utf-8')
        for target in re.findall(r'\[[^\]\n]+\]\(([^)]+)\)', text):
            resolve_local_link(path, target, ROOT)
    instructions = [p for p in paths if p.name == 'AGENTS.md']
    require(sum(p.stat().st_size for p in instructions) < 32768, 'Instructions exceed 32 KiB')
    require(all(p.stat().st_size <= 8192 for p in instructions), 'Instruction file exceeds 8 KiB')
    env = (ROOT / '.env.example').read_text()
    for key in ('POSTGRES_PASSWORD', 'OPENROUTER_API_KEY', 'LLM_BUDGET_USD',
                'LLM_PROVIDER', 'LLM_OWNER_DAILY_USD', 'LLM_REQUEST_CAP_USD',
                'LLM_CONTEXT_TOKENS', 'LLM_INPUT_USD_PER_TOKEN', 'LLM_OUTPUT_USD_PER_TOKEN'):
        require(f'{key}=\n' in env, f'{key} must be empty placeholder')
    require('LLM_PRIMARY_MODEL=google/gemini-2.5-flash-lite\n' in env,
            'Only the confirmed model may be preselected')
    require('LLM_FALLBACK_MODEL=\n' in env, 'Fallback must be disabled by default')
    require('LLM_FALLBACK_REVIEWED=false\n' in env, 'Fallback requires explicit review')
    for key in ('LLM_ADAPTER', 'STT_ADAPTER', 'PUSH_ADAPTER'):
        require(f'{key}=fake' in env, f'{key} must default to fake')
    check_private_env(ROOT, workspace)
    for path in (p for p in paths if p.suffix == '.json'):
        json.loads(path.read_text(encoding='utf-8'))
    print(f'PASS: {len(REQUIRED)} paths; local links; instruction budget; fake defaults; JSON parse')


def source_files(root=None):
    """Skip known generated/cache/private trees; keep all source/contract checks."""
    root = ROOT if root is None else root
    excluded = {
        '.git', '.venv', '__pycache__', '.pytest_cache', '.ruff_cache', '.dart_tool', '.firebase',
        '.gradle', '.idea', 'build', 'Pods', '.symlinks', 'backups', 'logs', 'tmp',
        'node_modules',
    }
    for directory, children, filenames in os.walk(root, followlinks=False):
        base = Path(directory)
        children[:] = [name for name in children if name not in excluded
                       and not (base / name).is_symlink()
                       and not (base / name).is_junction()
                       and (base / name).relative_to(root).as_posix() != 'data/private']
        for name in filenames:
            path = base / name
            if not path.is_symlink():
                yield path


def check_financial_references():
    document = json.loads((ROOT / 'tests/fixtures/financial_cases.json').read_text())
    seen = set()
    for c in document['cases']:
        require(c['id'] not in seen, f'Duplicate case: {c["id"]}')
        seen.add(c['id'])
        opening, as_of = timestamp(c['opening_at']), timestamp(c['as_of'])
        require(opening <= as_of and c['horizon_days'] == 30, 'Invalid reference window')
        balance, threshold = money(c['opening_balance']), money(c['safe_balance'])
        require(threshold >= 0, 'Negative safe threshold')
        for t in c['transactions']:
            amount, at = money(t['amount']), timestamp(t['occurred_at'])
            require(amount > 0 and t['kind'] in ('income', 'expense'), 'Invalid transaction')
            require(opening < at <= as_of, 'Actual outside reference window')
            require(type(t['confirmed']) is bool and type(t['deleted']) is bool, 'Invalid tx state')
            if t['confirmed'] and not t['deleted']:
                balance += amount if t['kind'] == 'income' else -amount
        current = balance
        timeline = []
        for offset in range(1, 31):
            target = as_of.date() + timedelta(days=offset)
            for e in c['remaining_events']:
                amount = money(e['amount'])
                require(amount > 0 and e['kind'] in ('income', 'expense'), 'Invalid remaining event')
                if date.fromisoformat(e['due_on']) == target:
                    balance += amount if e['kind'] == 'income' else -amount
            timeline.append(balance)
        expected = c['expected']
        values = {'current_balance': current,
                  'minimum_forecast_balance': min(timeline),
                  'ending_forecast_balance': timeline[-1]}
        for key, actual in values.items():
            require(actual == money(expected[key]), f'{c["id"]}: wrong {key}: {actual}')
        require((current < threshold) is expected['current_below_safe'], f'{c["id"]}: current risk')
        require(any(v < threshold for v in timeline) is expected['forecast_below_safe'],
                f'{c["id"]}: forecast risk')
    print(f'PASS: {len(seen)} synthetic financial arithmetic references (not product tests)')


def check_nlp_shapes():
    document = json.loads((ROOT / 'tests/fixtures/nlp_cases.json').read_text())
    require(timestamp(document['reference_at']).date() == date(2026, 10, 17), 'Changed reference date')
    schema = json.loads((ROOT / 'contracts/transaction-draft.schema.json').read_text())
    sample = json.loads((ROOT / 'contracts/examples/freelance-draft.json').read_text())
    require(set(sample) == set(schema['required']), 'Draft sample top-level keys mismatch')
    require(sample['schema_version'] == '0.1' and sample['status'] == 'needs_confirmation',
            'Invalid sample version/status')
    item_keys = set(schema['properties']['items']['items']['required'])
    for item in sample['items']:
        require(set(item) == item_keys, 'Draft sample item keys mismatch')
        require(money(item['amount']) > 0, 'Invalid sample amount')
        date.fromisoformat(item['occurred_on'])
    seen = set()
    for c in document['cases']:
        require(c['id'] not in seen and bool(c['input'].strip()), 'Duplicate/empty NLP case')
        seen.add(c['id'])
        expected = c['expected']
        require(expected['status'] in ('needs_confirmation', 'needs_clarification'), 'Invalid NLP status')
        require(bool(expected['items']), 'Empty NLP expected items')
        for item in expected['items']:
            require(item['kind'] in ('income', 'expense', None), 'Invalid NLP direction')
            if item['amount'] is not None:
                require(money(item['amount']) > 0, 'Invalid NLP amount')
            if item['occurred_on'] is not None:
                date.fromisoformat(item['occurred_on'])
            if expected['status'] == 'needs_confirmation':
                require(all(item[k] is not None for k in ('kind', 'amount', 'occurred_on')),
                        'Confirmation expectation missing financial values')
    print(f'PASS: {len(seen)} NLP expectation shapes + draft sample key alignment')
    print('NOTE: not a full JSON Schema validator and not a live LLM evaluation.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--workspace', action='store_true',
                        help='Permit an ignored, untracked local .env; not for kit packaging')
    args = parser.parse_args()
    try:
        check_files(args.workspace)
        check_financial_references()
        check_nlp_shapes()
    except (ValueError, KeyError, OSError) as exc:
        print(f'FAIL: {exc}', file=sys.stderr)
        return 1
    print('PASS: preparation integrity only; application/runtime checks are separate.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
