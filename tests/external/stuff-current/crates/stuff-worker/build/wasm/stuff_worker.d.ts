/* tslint:disable */
/* eslint-disable */

export function generation_id_valid(text: string): boolean;

export function map_asset_json(routes_json: string, host: string, raw_path: string): string;

export function oci_auth_challenge_json(): string;

export function oci_auth_check(header: string, token: string): boolean;

export function oci_blob_json(method: string, digest: string, size: bigint, headers_json: string): string;

export function oci_error_json(code: string, detail: string): string;

export function oci_generation_json(repository: string, repositories_json: string, blobs_text: string, referrers_json: string, manifest_body: string, reference: string, available_blobs_json: string, available_manifests_json: string, public_url: string): string;

export function oci_manifest_json(repository: string, repository_text: string, reference: string, head: boolean): string;

export function oci_manifest_put_json(repository: string, digest: string): string;

export function oci_manifest_refs_json(body: string): string;

export function oci_method_not_allowed_json(): string;

export function oci_mount_json(repository: string, digest: string): string;

export function oci_ping_json(): string;

export function oci_referrers_json(repository: string, subject: string, referrers_text: string, artifact_type?: string | null, n?: number | null, last?: string | null): string;

export function oci_request_json(method: string, raw_target: string): string;

export function oci_session_json(repository: string, writer_origin: string, secret: string, now: bigint, upload_id: string): string;

export function oci_tags_json(repository: string, repository_text: string, n?: number | null, last?: string | null): string;

export function oci_write_request_json(method: string, target: string): string;

export function plan_object_response_json(route: string, method: string, key: string, headers_json: string, size: bigint, etag: string): string;

export function render_unified_index_json(catalogs_json: string, routes_json: string, request_origin: string): string;

export function render_unified_llms_txt_json(catalogs_json: string, routes_json: string, request_origin: string): string;

export function resolve_direct_alias_json(key_prefix: string, key: string): string;

export function resolve_npm_tarball_json(pointer_key: string, packument_text: string, version: string): string;

export function resolve_pointer_json(pointer_key: string, pointer_text: string, rel_path: string): string;

export type InitInput = RequestInfo | URL | Response | BufferSource | WebAssembly.Module;

export interface InitOutput {
    readonly memory: WebAssembly.Memory;
    readonly generation_id_valid: (a: number, b: number) => number;
    readonly map_asset_json: (a: number, b: number, c: number, d: number, e: number, f: number) => [number, number];
    readonly oci_auth_challenge_json: () => [number, number];
    readonly oci_auth_check: (a: number, b: number, c: number, d: number) => number;
    readonly oci_blob_json: (a: number, b: number, c: number, d: number, e: bigint, f: number, g: number) => [number, number];
    readonly oci_error_json: (a: number, b: number, c: number, d: number) => [number, number];
    readonly oci_generation_json: (a: number, b: number, c: number, d: number, e: number, f: number, g: number, h: number, i: number, j: number, k: number, l: number, m: number, n: number, o: number, p: number, q: number, r: number) => [number, number];
    readonly oci_manifest_json: (a: number, b: number, c: number, d: number, e: number, f: number, g: number) => [number, number];
    readonly oci_manifest_put_json: (a: number, b: number, c: number, d: number) => [number, number];
    readonly oci_manifest_refs_json: (a: number, b: number) => [number, number];
    readonly oci_method_not_allowed_json: () => [number, number];
    readonly oci_mount_json: (a: number, b: number, c: number, d: number) => [number, number];
    readonly oci_ping_json: () => [number, number];
    readonly oci_referrers_json: (a: number, b: number, c: number, d: number, e: number, f: number, g: number, h: number, i: number, j: number, k: number) => [number, number];
    readonly oci_request_json: (a: number, b: number, c: number, d: number) => [number, number];
    readonly oci_session_json: (a: number, b: number, c: number, d: number, e: number, f: number, g: bigint, h: number, i: number) => [number, number];
    readonly oci_tags_json: (a: number, b: number, c: number, d: number, e: number, f: number, g: number) => [number, number];
    readonly oci_write_request_json: (a: number, b: number, c: number, d: number) => [number, number];
    readonly plan_object_response_json: (a: number, b: number, c: number, d: number, e: number, f: number, g: number, h: number, i: bigint, j: number, k: number) => [number, number];
    readonly render_unified_index_json: (a: number, b: number, c: number, d: number, e: number, f: number) => [number, number];
    readonly render_unified_llms_txt_json: (a: number, b: number, c: number, d: number, e: number, f: number) => [number, number];
    readonly resolve_direct_alias_json: (a: number, b: number, c: number, d: number) => [number, number];
    readonly resolve_npm_tarball_json: (a: number, b: number, c: number, d: number, e: number, f: number) => [number, number];
    readonly resolve_pointer_json: (a: number, b: number, c: number, d: number, e: number, f: number) => [number, number];
    readonly __wbindgen_externrefs: WebAssembly.Table;
    readonly __wbindgen_malloc: (a: number, b: number) => number;
    readonly __wbindgen_realloc: (a: number, b: number, c: number, d: number) => number;
    readonly __wbindgen_free: (a: number, b: number, c: number) => void;
    readonly __wbindgen_start: () => void;
}

export type SyncInitInput = BufferSource | WebAssembly.Module;

/**
 * Instantiates the given `module`, which can either be bytes or
 * a precompiled `WebAssembly.Module`.
 *
 * @param {{ module: SyncInitInput }} module - Passing `SyncInitInput` directly is deprecated.
 *
 * @returns {InitOutput}
 */
export function initSync(module: { module: SyncInitInput } | SyncInitInput): InitOutput;

/**
 * If `module_or_path` is {RequestInfo} or {URL}, makes a request and
 * for everything else, calls `WebAssembly.instantiate` directly.
 *
 * @param {{ module_or_path: InitInput | Promise<InitInput> }} module_or_path - Passing `InitInput` directly is deprecated.
 *
 * @returns {Promise<InitOutput>}
 */
export default function __wbg_init (module_or_path?: { module_or_path: InitInput | Promise<InitInput> } | InitInput | Promise<InitInput>): Promise<InitOutput>;
