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

/* People.cls -- the classes of the bound example (examples/People.rex): a
   Person over five tables of the database ent, as oorexx_mapped_objects maps
   them.  Tom Dyer's example: a Person from ent.per, its addresses from
   ent.addr through the link table ent.per_addr.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5). */

::class Person public
::annotate class Person table "ent.per" key "per_id" generate "max"
::attribute id
::annotate attribute id column "per_id"
::attribute name
::annotate attribute name column "per_name"
::attribute phone
::annotate attribute phone column "phone" table "ent.per_ext"
::attribute active
::annotate attribute active column "per_active"
::attribute addresses
::annotate attribute addresses many "Address" link "ent.per_addr" from "per_id" to "addr_id"
::attribute notes
::annotate attribute notes many "Note" column "per_id"
::attribute employer
::annotate attribute employer one "Company" column "per_company"

::class Address public
::annotate class Address table "ent.addr" key "addr_id" generate "max"
::attribute street
::annotate attribute street column "addr_street"
::attribute town
::annotate attribute town column "addr_town"

::class Note public
::annotate class Note table "ent.note" key "note_id" generate "max"
::attribute text
::annotate attribute text column "note_text"

::class Company public
::annotate class Company table "ent.com" key "com_id"
::attribute name
::annotate attribute name column "com_name"
