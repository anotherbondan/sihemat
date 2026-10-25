#!/usr/bin/env python3
"""Dependency-free design-contract integrity, not OpenAPI or runtime validation."""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def check(validate_schemas=False):
    spec = json.loads((ROOT / 'contracts/openapi-v0.2.json').read_text(encoding='utf-8'))
    examples = json.loads(
        (ROOT / 'contracts/examples/delivery-v0.2.json').read_text(encoding='utf-8')
    )

    def require(condition, message):
        if not condition:
            raise ValueError(message)

    def resolve(value):
        if isinstance(value, dict) and '$ref' in value:
            ref = value['$ref']
            require(ref.startswith('#/'), f'Unexpected external reference: {ref}')
            result = spec
            for part in ref[2:].split('/'):
                result = result[part.replace('~1', '/').replace('~0', '~')]
            return result
        return value

    def walk(value):
        if isinstance(value, dict):
            resolve(value)
            for child in value.values():
                walk(child)
        elif isinstance(value, list):
            for child in value:
                walk(child)

    require(spec['openapi'] == '3.1.0', 'Unexpected OpenAPI version')
    require(spec['info']['version'] == examples['contract_version'], 'Version mismatch')
    require(examples['synthetic'] is True, 'Examples must be synthetic')
    require(spec['security'] == [{'firebaseIdToken': []}], 'Missing Firebase security')
    walk(spec)
    operations = {}
    for path in spec['paths'].values():
        for method, operation in path.items():
            if method not in ('get', 'put', 'post', 'delete', 'patch'):
                continue
            name = operation['operationId']
            require(name not in operations, f'Duplicate operation: {name}')
            require('security' not in operation, f'Unexpected security override: {name}')
            operations[name] = operation
    require(set(operations) == {
        'getProfile', 'getConsent', 'acknowledgeConsent', 'transcribeAudio', 'deleteAccount'
    }, 'Delivery surface changed without checker review')
    covered = set()
    for case in examples['cases']:
        name, status = case['operation_id'], case['status']
        response = resolve(operations[name]['responses'][status])
        resolve(response['content']['application/json']['schema'])
        require(isinstance(case['response'], dict), 'Response must be an object')
        covered.add((name, int(status) < 400))
    for name in operations:
        require((name, True) in covered and (name, False) in covered,
                f'Missing success/error examples: {name}')
    print(f'PASS: {len(operations)} authenticated design operations; local references; '
          f'{len(examples["cases"])} success/error example mappings')
    print('NOTE: structural integrity only, not full OpenAPI/schema or runtime validation.')
    if validate_schemas:
        # Optional local check; do not add an application dependency for prep tooling.
        from jsonschema import Draft202012Validator, FormatChecker

        def expand(value):
            if isinstance(value, dict):
                if '$ref' in value:
                    return expand(resolve(value))
                return {key: expand(child) for key, child in value.items()}
            if isinstance(value, list):
                return [expand(child) for child in value]
            return value

        schemas = spec['components']['schemas']
        for schema in schemas.values():
            Draft202012Validator.check_schema(schema)
        count = 0
        for case in examples['cases']:
            operation = operations[case['operation_id']]
            response = expand(operation['responses'][case['status']])
            schema = response['content']['application/json']['schema']
            Draft202012Validator(schema, format_checker=FormatChecker()).validate(
                case['response']
            )
            count += 1
            if 'request' in case:
                schema = expand(operation['requestBody']['content']['application/json']['schema'])
                Draft202012Validator(schema, format_checker=FormatChecker()).validate(
                    case['request']
                )
                count += 1
        print(f'PASS: {len(schemas)} JSON Schemas; {count} synthetic payloads with formats')
        print('NOTE: not full OpenAPI, multipart audio or runtime parity validation.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--validate-schemas', action='store_true',
                        help='Also validate JSON payloads; requires local jsonschema package')
    check(parser.parse_args().validate_schemas)
