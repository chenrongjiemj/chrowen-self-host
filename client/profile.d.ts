// SPDX-License-Identifier: AGPL-3.0-only
export interface ServerProfile {
  readonly ip: string
  readonly key: string
  readonly host: string
  readonly relay: string
  readonly config: string
  readonly qrText: string
  readonly windowsFilename: string
}

export declare const windowsClient: Readonly<{
  version: string
  url: string
  size: number
  sha256: string
}>

export declare function isServerIp(input: string): boolean
export declare function parseProfile(line: string, expectedIp?: string): ServerProfile
export declare function prepareWindowsCopy(file: File, profile: ServerProfile): Promise<File>
