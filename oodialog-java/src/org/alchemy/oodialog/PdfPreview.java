/*
 * Optional PDF preview for ooDialog Java. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;
import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.*;
import java.util.concurrent.TimeUnit;

/** Optional, bounded Poppler preview. No shell, network request, or runtime JAR dependency. */
final class PdfPreview {
    static final int MAX_PAGES=12,MAX_EDGE=1400,MAX_BYTES=32*1024*1024;
    static String executable(){return System.getProperty("oodialog.java.pdfRenderer","pdftoppm");}
    static List<BufferedImage> render(byte[] bytes,String executable)throws IOException,InterruptedException{
        if(executable.isBlank()||executable.equalsIgnoreCase("off"))throw new IOException("PDF preview disabled");
        if(bytes.length<5||bytes.length>MAX_BYTES||!new String(bytes,0,5,StandardCharsets.US_ASCII).equals("%PDF-"))throw new IOException("PDF preview input exceeds limit or has invalid header");
        Path dir=Files.createTempDirectory("oodialog-pdf-");
        Process p=null;
        try{
            Path input=dir.resolve("document.pdf"),prefix=dir.resolve("page");
            Files.write(input,bytes,StandardOpenOption.CREATE_NEW);
            p=new ProcessBuilder(executable,"-f","1","-l",Integer.toString(MAX_PAGES),"-scale-to",Integer.toString(MAX_EDGE),"-png",input.toString(),prefix.toString())
                .redirectOutput(ProcessBuilder.Redirect.DISCARD).redirectError(ProcessBuilder.Redirect.DISCARD).start();
            if(!p.waitFor(20,TimeUnit.SECONDS))throw new IOException("PDF preview timed out");
            if(p.exitValue()!=0)throw new IOException("PDF renderer exited "+p.exitValue());
            List<Path> paths;
            try(var files=Files.list(dir)){paths=files.filter(f->f.getFileName().toString().matches("page-[0-9]+\\.png"))
                .sorted(Comparator.comparingInt(f->Integer.parseInt(f.getFileName().toString().replaceAll("[^0-9]","")))).toList();}
            if(paths.isEmpty()||paths.size()>MAX_PAGES)throw new IOException("PDF renderer returned invalid page count");
            List<BufferedImage> pages=new ArrayList<>();
            for(Path path:paths){
                if(Thread.currentThread().isInterrupted())throw new InterruptedException();
                try(var in=ImageIO.createImageInputStream(path.toFile())){
                    if(in==null)throw new IOException("PDF page is not readable");
                    var readers=ImageIO.getImageReaders(in);if(!readers.hasNext())throw new IOException("PDF page is not an image");
                    var reader=readers.next();
                    try{
                        reader.setInput(in,true,true);int w=reader.getWidth(0),h=reader.getHeight(0);
                        if(w<1||h<1||w>MAX_EDGE||h>MAX_EDGE)throw new IOException("PDF page exceeds raster limit");
                        pages.add(reader.read(0));
                    }finally{reader.dispose();}
                }
            }
            return List.copyOf(pages);
        }finally{
            if(p!=null&&p.isAlive()){
                p.destroyForcibly();
                // Cancellation sets interrupt status; do not leave a renderer running
                // against a directory that is about to be removed.
                boolean interrupted=Thread.interrupted();
                try{p.waitFor(2,TimeUnit.SECONDS);}catch(InterruptedException ex){interrupted=true;}
                finally{if(interrupted)Thread.currentThread().interrupt();}
            }
            try(var paths=Files.walk(dir)){for(Path f:paths.sorted(Comparator.reverseOrder()).toList())Files.deleteIfExists(f);}
            catch(IOException ex){/* A platform may delay releasing file handles. */dir.toFile().deleteOnExit();}
        }
    }
    private PdfPreview(){}
}
