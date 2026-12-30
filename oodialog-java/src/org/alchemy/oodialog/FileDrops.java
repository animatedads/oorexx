/*
 * ooDialog Java desktop file delivery. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;

import java.awt.*;
import java.awt.datatransfer.*;
import java.awt.dnd.*;
import java.awt.event.*;
import java.io.*;
import java.nio.ByteBuffer;
import java.nio.channels.SeekableByteChannel;
import java.nio.file.*;
import java.util.*;
import java.util.List;

/** EDT-owned file-drop registry and native AWT drop targets.
 * No copies are made on the normal path: Rexx opens the original local files.
 */
final class FileDrops {
    static final int MAX_CHUNK=786432;
    interface Receiver {
        boolean accepts(Component host,Point point);
        boolean receive(Component host,Point point,Transferable data);
    }
    record Batch(String owner,List<Path> paths){}
    private final Map<String,Batch> batches=new HashMap<>();
    private long next;
    private final boolean headless;
    private final Receiver receiver;
    private record Binding(DropTarget before,DropTarget installed,ContainerListener listener){}
    private final Map<Component,Binding> bindings=new IdentityHashMap<>();
    FileDrops(boolean headless,Receiver receiver){this.headless=headless;this.receiver=receiver;}

    /** Attach to descendants too: Swing text controls already own a drop target. */
    void install(Component c){
        if(headless||c instanceof javax.swing.CellRendererPane||bindings.containsKey(c))return;
        DropTarget previous=c.getDropTarget();
        DropTarget target=new DropTarget(c,DnDConstants.ACTION_COPY,new DropTargetAdapter(){
            private boolean eligible(DropTargetDragEvent e){
                return e.isDataFlavorSupported(DataFlavor.javaFileListFlavor)
                    &&(e.getSourceActions()&DnDConstants.ACTION_COPY)!=0&&receiver.accepts(c,e.getLocation());
            }
            @Override public void dragEnter(DropTargetDragEvent e){dragOver(e);}
            @Override public void dragOver(DropTargetDragEvent e){if(eligible(e))e.acceptDrag(DnDConstants.ACTION_COPY);else e.rejectDrag();}
            @Override public void dropActionChanged(DropTargetDragEvent e){dragOver(e);}
            @Override public void drop(DropTargetDropEvent e){
                if(!e.isDataFlavorSupported(DataFlavor.javaFileListFlavor)||(e.getSourceActions()&DnDConstants.ACTION_COPY)==0||!receiver.accepts(c,e.getLocation())){e.rejectDrop();return;}
                e.acceptDrop(DnDConstants.ACTION_COPY);
                boolean ok=false;
                try{ok=receiver.receive(c,e.getLocation(),e.getTransferable());}finally{e.dropComplete(ok);}
            }
        },true);
        ContainerListener listener=c instanceof Container?new ContainerAdapter(){
            public void componentAdded(ContainerEvent e){install(e.getChild());}
            public void componentRemoved(ContainerEvent e){uninstall(e.getChild());}
        }:null;
        bindings.put(c,new Binding(previous,target,listener));
        if(c instanceof Container container){container.addContainerListener(listener);for(Component child:container.getComponents())install(child);}
    }
    void uninstall(Component c){
        Binding binding=bindings.remove(c);if(binding==null)return;
        if(c instanceof Container container){container.removeContainerListener(binding.listener);for(Component child:container.getComponents())uninstall(child);}
        if(c.getDropTarget()==binding.installed)c.setDropTarget(binding.before);
        binding.installed.setComponent(null);
    }
    /** Only regular files, preserving original order and exact names. */
    static List<Path> paths(Transferable transfer){
        try{
            if(!transfer.isDataFlavorSupported(DataFlavor.javaFileListFlavor))return List.of();
            Object data=transfer.getTransferData(DataFlavor.javaFileListFlavor);
            if(!(data instanceof List<?> entries))return List.of();
            List<Path> found=new ArrayList<>();
            for(Object v:entries)if(v instanceof File f){
                try{Path p=f.toPath().toAbsolutePath();
                    if(Files.isRegularFile(p)&&Files.isReadable(p))found.add(p);
                }catch(InvalidPathException|SecurityException ignored){}
            }
            return List.copyOf(found);
        }catch(UnsupportedFlavorException|IOException|SecurityException e){return List.of();}
    }
    String retain(String owner,List<Path> paths){
        if(paths.isEmpty())return "";
        String token=Long.toString(++next);batches.put(token,new Batch(owner,List.copyOf(paths)));return token;
    }
    Path file(String token,int index){
        Batch b=batches.get(token);
        return b==null||index<0||index>=b.paths.size()?null:b.paths.get(index);
    }
    String path(String token,int i){Path p=file(token,i);return p==null?"":p.toString();}
    String name(String token,int i){Path p=file(token,i);return p==null?"":p.getFileName().toString();}
    String size(String token,int i){
        Path p=file(token,i);if(p==null)return "0";
        try{return Long.toString(Files.size(p));}catch(IOException|SecurityException e){return "0";}
    }
    String piece(String token,int i,long offset,int length){
        Path p=file(token,i);
        if(offset<0||length<0||length>MAX_CHUNK)throw new IllegalArgumentException("invalid drop read range");
        if(p==null||length==0)return "";
        try(SeekableByteChannel ch=Files.newByteChannel(p,StandardOpenOption.READ)){
            ch.position(offset);ByteBuffer b=ByteBuffer.allocate(length);
            while(b.hasRemaining()&&ch.read(b)>0){}
            return Base64.getEncoder().encodeToString(Arrays.copyOf(b.array(),b.position()));
        }catch(IOException|SecurityException e){return "";}
    }
    String free(String token){batches.remove(token);return "1";}
    void destroy(String owner){batches.values().removeIf(batch->batch.owner.equals(owner));}
    void close(){for(Component c:new ArrayList<>(bindings.keySet()))uninstall(c);batches.clear();}
}
