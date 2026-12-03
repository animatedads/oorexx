/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer. All rights reserved.                          */
/*                                                                            */
/* This program and the accompanying materials are made available under       */
/* the terms of the Common Public License v1.0 which accompanies this         */
/* distribution. A copy is also available at the following address:           */
/* https://www.oorexx.org/license.html                                        */
/*                                                                            */
/* Redistribution and use in source and binary forms, with or                 */
/* without modification, are permitted provided that the following            */
/* conditions are met:                                                        */
/*                                                                            */
/* Redistributions of source code must retain the above copyright             */
/* notice, this list of conditions and the following disclaimer.              */
/* Redistributions in binary form must reproduce the above copyright          */
/* notice, this list of conditions and the following disclaimer in            */
/* the documentation and/or other materials provided with the distribution.   */
/*                                                                            */
/* Neither the name of Tom Dyer nor the names of the contributors             */
/* may be used to endorse or promote products derived from this               */
/* software without specific prior written permission.                        */
/*                                                                            */
/* THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS        */
/* "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT          */
/* LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS          */
/* FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT   */
/* OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,      */
/* SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED   */
/* TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA,        */
/* OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY     */
/* OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING    */
/* NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS         */
/* SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.               */
/*                                                                            */
/*----------------------------------------------------------------------------*/

/* OodBroker.cls -- the editors' secret store as a provider for the estate's
   Secret Broker, for the plugins that call out (assist, git, ssc).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   The store is OodSecrets (OodPlugins.cls): this page's memory, never saved,
   never shown again.  A plugin names a secret by its reference; the broker
   hands it out as a lease, and only to a trusted consumer, as the estate's
   transports take theirs.  This is the session secret provider; a provider
   brokered by a server can stand in its place behind the same
   SecretProviderBase (OodSecrets~provider). */

::requires "SecretBroker.cls"

::class OodSecretsProvider public subclass SecretProviderBase
::method init
  expose store
  use strict arg store
  self~init:super
::method resolve
  expose store
  use strict arg reference
  if \store~has(reference) then return .SecretProviderResult~new(.false, "", "SECRET_NOT_FOUND")
  return .SecretProviderResult~new(.true, store~acquire(reference), "")
::method module_version class
  return "0.8.0"
::method module_lastChanged class
  return "2026-11-15"
::method module_version
  return "0.8.0"
::method module_lastChanged
  return "2026-11-15"

/* A plugin's way to a secret: a broker over the host's store (or the provider
   the store names), one lease, retired at once.  Answers the value, or .nil
   when it is not there; the caller puts it into a header and drops it. */
::class OodSecretUse public
::method value class
  use strict arg host, reference
  lease = self~broker(host)~acquire(reference)
  r = lease~secretForTrustedConsumer
  lease~retire
  if \r~ok then return .nil
  return r~value
-- the broker: over the provider OodSecrets names, if one is set, else the store
::method broker class
  use strict arg host
  provider = host~secrets~class~provider
  if \provider~isA(.SecretProviderBase) then provider = .OodSecretsProvider~new(host~secrets)
  return .SecretBroker~new(provider)
::method module_version class
  return "0.8.0"
::method module_lastChanged class
  return "2026-11-15"
