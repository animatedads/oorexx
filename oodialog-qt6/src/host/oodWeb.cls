/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.                */
/* All rights reserved.                                                       */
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
/* Neither the name of Rexx Language Association nor the names                */
/* of its contributors may be used to endorse or promote products             */
/* derived from this software without specific prior written permission.      */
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
/* oodWeb.cls (host side) for ooDialog on Qt6 (Linux): gives ooDialog/WASM this renderer's
 * reader of binary Windows resources before the program starts.
 *
 * Architecture: Tom Dyer.  Coding: Claude (Fable 5.2), 2026-12-10.
 *
 * The generated ooDialog.cls requires 'oodWeb.cls'.  A host puts this file where ooDialog.cls
 * finds it (beside it), and ooDialog/WASM's own oodWeb.cls, unchanged, in the directory ood/
 * beside this file, with oodKdeIcons.txt.  Loading goes: ooDialog.cls requires this file, this
 * file requires ood/oodWeb.cls, whose first lines make .oodn; then the line below runs, and
 * then ooDialog.cls and the program.  It is the only place a host's own code runs between
 * oodWeb.cls making .oodn and the program's first ResDialog, BinaryMenuBar or ResourceImage,
 * which ask .oodn for the reader before they reach the renderer.
 *
 * .oodn~resourceProvider is the attribute oodWeb.cls documents for plugging a reader in; a
 * program that sets its own later replaces this one.  .js~resourceProvider (src/js.cls) is
 * alchemy's oorexx_win_resources found on REXX_PATH, or .nil.  The public classes of
 * ood/oodWeb.cls reach ooDialog.cls through this file, as ooRexx hands on what a required
 * file requires.
 */
if .oodn~resourceProvider == .nil then .oodn~resourceProvider = .js~resourceProvider

::requires "ood/oodWeb.cls"
