/*
 * ooDialog Java standby printer. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;

import javax.swing.*;
import javax.print.*;
import javax.print.attribute.*;
import java.awt.*;
import java.awt.image.BufferedImage;
import java.awt.print.*;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.HexFormat;
import java.util.Locale;
import javax.imageio.ImageIO;

/** User-initiated delivery of bytes, not a path on the originating Rexx filesystem. */
final class Delivery implements AutoCloseable {
    private static final int MAX_BYTES=64*1024*1024;
    record Document(String name,String mime,String title,byte[] bytes) {
        String magic(){return new String(bytes,0,Math.min(5,bytes.length),StandardCharsets.ISO_8859_1);}
        void save(Path to,boolean replace)throws IOException{
            if(replace)Files.write(to,bytes,StandardOpenOption.CREATE,StandardOpenOption.TRUNCATE_EXISTING);
            else Files.write(to,bytes,StandardOpenOption.CREATE_NEW);
        }
        String extension(){return switch(mime.toLowerCase(Locale.ROOT)){
            case "application/pdf"->".pdf"; case "image/png"->".png";
            case "image/jpeg"->".jpg";case "image/gif"->".gif";case "image/bmp"->".bmp";
            case "image/svg+xml"->".svg";default->mime.startsWith("text/")?".txt":".bin";
        };}
    }
    private final boolean headless;
    private Document current;
    private JFrame window;
    private SwingWorker<java.util.List<BufferedImage>,Void> pdfWorker;
    Delivery(boolean headless){this.headless=headless;}
    static Document decode(String name,String mime,String hex,String title){
        if(hex.length()>2L*MAX_BYTES)throw new IllegalArgumentException("delivery exceeds 64 MiB");
        name=name.replace('\\','/');name=name.substring(name.lastIndexOf('/')+1).replaceAll("[\\p{Cntrl}<>:\"|?*]","_");
        if(name.isBlank()||name.equals(".")||name.equals(".."))name="file";
        if(name.length()>180)name=name.substring(0,180);
        return new Document(name,mime.toLowerCase(Locale.ROOT).strip(),title.isEmpty()?name:title,HexFormat.of().parseHex(hex));
    }
    Document current(){return current;}
    String deliver(String name,String mime,String hex,String title){
        Document doc;
        try{doc=decode(name,mime,hex,title);}catch(IllegalArgumentException e){return "-1";}
        close();current=doc;
        if(!headless)show(doc);
        return Integer.toString(doc.bytes.length);
    }
    /** Render text as literal text, never executable HTML. Raster size is bounded before decoding. */
    static JComponent preview(Document doc){
        if(doc.mime.startsWith("text/")){
            JTextArea text=new JTextArea(new String(doc.bytes,0,Math.min(doc.bytes.length,2*1024*1024),StandardCharsets.UTF_8));
            text.setEditable(false);text.setCaretPosition(0);
            if(doc.bytes.length>2*1024*1024)text.append("\n[Preview truncated; Save retains all bytes.]");
            return text;
        }
        if(doc.mime.equals("image/svg+xml"))try{return new JLabel(new ImageIcon(SvgImage.decode(doc.bytes)));}catch(IOException ignored){}
        if(doc.mime.startsWith("image/"))try(var input=ImageIO.createImageInputStream(new ByteArrayInputStream(doc.bytes))){
            if(input!=null){var readers=ImageIO.getImageReaders(input);
                if(readers.hasNext()){var reader=readers.next();
                    try{reader.setInput(input,true,true);
                        if((long)reader.getWidth(0)*reader.getHeight(0)<=16_000_000){
                            BufferedImage image=reader.read(0);if(image!=null)return new JLabel(new ImageIcon(image));
                        }
                    }finally{reader.dispose();}
                }
            }
        }catch(IOException|RuntimeException ignored){}
        JLabel label=new JLabel("Preview unavailable: use Open or Save ("+doc.bytes.length+" bytes).",SwingConstants.CENTER);
        label.setName("delivery-unavailable");return label;
    }
    private void show(Document doc){
        JFrame panel=new JFrame(doc.title);window=panel;panel.setDefaultCloseOperation(WindowConstants.DISPOSE_ON_CLOSE);
        panel.setModalExclusionType(java.awt.Dialog.ModalExclusionType.APPLICATION_EXCLUDE);
        JPanel bar=new JPanel(new FlowLayout(FlowLayout.RIGHT));
        JComponent view=preview(doc);
        JLabel caption=new JLabel();caption.setText("File: "+doc.name+" ("+doc.bytes.length+" bytes)");
        // A file name must not start an HTML label.
        caption.putClientProperty("html.disable",Boolean.TRUE);
        bar.add(caption);
        button(bar,"Print",()->print(panel,doc,view));
        button(bar,"Open",()->open(panel,doc));
        button(bar,"Save",()->save(panel,doc));
        button(bar,"Close",()->{if(window==panel)close();else panel.dispose();});
        panel.add(bar,BorderLayout.NORTH);JScrollPane scroll=new JScrollPane(view);panel.add(scroll);panel.setSize(760,580);
        if(doc.mime.equals("application/pdf"))loadPdf(doc,scroll);
        panel.setLocationRelativeTo(null);panel.setVisible(true);
        panel.addWindowListener(new java.awt.event.WindowAdapter(){public void windowClosed(java.awt.event.WindowEvent e){if(window==panel)close();}});
    }
    private void loadPdf(Document doc,JScrollPane scroll){
        JLabel status=new JLabel("Preparing PDF preview…",SwingConstants.CENTER);scroll.setViewportView(status);
        pdfWorker=new SwingWorker<>(){
            protected java.util.List<BufferedImage> doInBackground()throws Exception{return PdfPreview.render(doc.bytes,PdfPreview.executable());}
            protected void done(){
                if(current!=doc||isCancelled())return;
                try{
                    JPanel pages=new JPanel();pages.setLayout(new BoxLayout(pages,BoxLayout.Y_AXIS));pages.setBackground(Color.GRAY);
                    JLabel caption=new JLabel("Preview — up to the first "+PdfPreview.MAX_PAGES+" pages; Open or Save for the complete PDF");
                    caption.setAlignmentX(Component.CENTER_ALIGNMENT);pages.add(caption);
                    for(BufferedImage image:get()){JLabel page=new JLabel(new ImageIcon(image));page.setAlignmentX(Component.CENTER_ALIGNMENT);pages.add(page);pages.add(Box.createVerticalStrut(8));}
                    scroll.setViewportView(pages);
                }catch(Exception ex){scroll.setViewportView(preview(doc));}
            }
        };
        pdfWorker.execute();
    }
    private static void button(JPanel bar,String name,Runnable action){JButton b=new JButton(name);b.addActionListener(e->action.run());bar.add(b);}
    private static void failure(Component parent,String action,Exception e){JOptionPane.showMessageDialog(parent,action+" failed: "+e.getMessage(),action,JOptionPane.ERROR_MESSAGE);}
    private static void save(JFrame panel,Document doc){
        JFileChooser chooser=new JFileChooser();try{chooser.setSelectedFile(Path.of(doc.name).toFile());}catch(InvalidPathException e){chooser.setSelectedFile(new File("document"+doc.extension()));}
        if(chooser.showSaveDialog(panel)!=JFileChooser.APPROVE_OPTION)return;
        Path target=chooser.getSelectedFile().toPath();boolean replace=Files.exists(target,LinkOption.NOFOLLOW_LINKS);
        if(replace&&JOptionPane.showConfirmDialog(panel,"Replace "+target+"?","Save",JOptionPane.YES_NO_OPTION)!=JOptionPane.YES_OPTION)return;
        try{doc.save(target,replace);}catch(IOException e){failure(panel,"Save",e);}
    }
    private static void open(JFrame panel,Document doc){
        try{
            if(!Desktop.isDesktopSupported()||!Desktop.getDesktop().isSupported(Desktop.Action.OPEN))throw new IOException("desktop viewer not available");
            // Private randomly named file; use a MIME-derived suffix, not an executable user filename.
            Path file=Files.createTempFile("oodialog-delivery-",doc.extension());
            file.toFile().deleteOnExit();doc.save(file,true);Desktop.getDesktop().open(file.toFile());
        }catch(IOException|RuntimeException e){failure(panel,"Open",e);}
    }
    private static void background(JFrame panel,Runnable job){
        new SwingWorker<Void,Void>(){
            protected Void doInBackground(){job.run();return null;}
            protected void done(){try{get();}catch(Exception e){failure(panel,"Print",e);}}
        }.execute();
    }
    private static void print(JFrame panel,Document doc,JComponent view){
        try{
            if(doc.mime.equalsIgnoreCase("application/pdf")){
                DocFlavor flavor=DocFlavor.BYTE_ARRAY.PDF;
                PrintService[] services=PrintServiceLookup.lookupPrintServices(flavor,null);
                if(services.length==0)throw new PrinterException("No PDF-capable print service. Open the PDF and print in its viewer.");
                PrintRequestAttributeSet attrs=new HashPrintRequestAttributeSet();
                PrintService selected=ServiceUI.printDialog(null,panel.getX(),panel.getY(),services,services[0],flavor,attrs);
                if(selected!=null)background(panel,()->{try{selected.createPrintJob().print(new SimpleDoc(doc.bytes,flavor,null),attrs);}catch(PrintException e){throw new IllegalStateException(e);}});
                return;
            }
            PrinterJob job=PrinterJob.getPrinterJob();
            if(view instanceof JTextArea){
                // Print the full text, not the bounded preview.
                JTextArea text=new JTextArea(new String(doc.bytes,StandardCharsets.UTF_8));
                text.setLineWrap(true);text.setWrapStyleWord(true);job.setPrintable(text.getPrintable(null,null));
            }else if(view instanceof JLabel label&&label.getIcon() instanceof ImageIcon image){
                job.setPrintable((g,page,index)->{
                    if(index!=0)return Printable.NO_SUCH_PAGE;
                    Graphics2D copy=(Graphics2D)g.create();try{
                        copy.translate(page.getImageableX(),page.getImageableY());
                        double scale=Math.min(page.getImageableWidth()/image.getIconWidth(),page.getImageableHeight()/image.getIconHeight());
                        copy.scale(scale,scale);copy.drawImage(image.getImage(),0,0,null);
                    }finally{copy.dispose();}return Printable.PAGE_EXISTS;
                });
            }else throw new PrinterException("Open the file and print it from its viewer.");
            if(job.printDialog())background(panel,()->{try{job.print();}catch(PrinterException e){throw new IllegalStateException(e);}});
        }catch(PrinterException|RuntimeException e){failure(panel,"Print",e);}
    }
    public void close(){if(pdfWorker!=null){pdfWorker.cancel(true);pdfWorker=null;}JFrame old=window;window=null;current=null;if(old!=null)old.dispose();}
}
