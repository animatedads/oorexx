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

/*----------------------------------------------------------------------------*/
/* OodBoundGraph.cls -- the mapped-object lines of a bound design, for the    */
/* Database Lab's graph (ChatGPT's): OBJECT and PART lines from               */
/* ObjectStore~graphLines (sphere mapped-objects, article graph-lines).       */
/*                                                                            */
/* Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                          */
/*                                                                            */
/* Run in a session of its own that has the design's data files (the mapped  */
/* objects package and its closure, the object's .cls, its databases), as a   */
/* bound run has: the designer's own session does not load them.             */
/*----------------------------------------------------------------------------*/

-- The graph lines of class clsName (in file) mapped over databases, given as
-- the form's DATABASES: "name=folder ..." (a relative folder is taken from
-- the current directory, where the data files are).  The class's parts'
-- classes are mapped with it, so their lines come too.
::routine oodBoundGraph public
  use strict arg file, clsName, databases
  store = .ObjectStore~new
  do pair over databases~space~makeArray(" ")
    parse var pair name "=" folder
    if folder == "" then folder = name
    store~attach(name, .File~new(folder)~absolutePath)
  end
  cls = .context~package~loadPackage(file)~findClass(clsName)
  if cls == .nil then raise syntax 93.900 array(clsName "is not a class of" file)
  store~map(cls)
  return store~graphLines

::requires "MappedObjects.cls"
