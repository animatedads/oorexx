package org.alchemy.oodialog;

import javax.swing.*;
import java.awt.*;
import java.awt.datatransfer.*;
import java.awt.event.*;
import java.io.*;
import java.nio.file.*;
import java.util.*;
import java.util.List;
import static org.alchemy.oodialog.RendererTest.*;

public final class FileDropTest {
    static int checks;
    static final String FS="\u001f";
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected ["+want+"] got ["+got+"]");}
    static String o(SwingRenderer r,String id,String name,String... args){return op(r,"1",id,name,args);}
    static Transferable files(File... files){
        return new Transferable(){
            public DataFlavor[] getTransferDataFlavors(){return new DataFlavor[]{DataFlavor.javaFileListFlavor};}
            public boolean isDataFlavorSupported(DataFlavor f){return f.equals(DataFlavor.javaFileListFlavor);}
            public Object getTransferData(DataFlavor f)throws UnsupportedFlavorException{if(!isDataFlavorSupported(f))throw new UnsupportedFlavorException(f);return List.of(files);}
        };
    }
    static void receive(SwingRenderer r,JComponent c,Point point,Transferable data,boolean want)throws Exception{
        SwingUtilities.invokeAndWait(()->same(r.receiveDrop(c,point,data),want));
    }
    static String event(SwingRenderer r,String owner,String control,Point p,int count){
        String[] fields=r.pollEvent("1000").split(FS,5);
        same(fields.length,5);same(fields[0],owner);same(fields[1],"DROP");same(fields[2],control);same(fields[4],p.x+" "+p.y+" "+count);return fields[3];
    }
    static void cmd(SwingRenderer r,String id,int code){same(r.pollEvent("1000"),"1"+FS+"CMD"+FS+id+FS+code+FS);}
    public static void main(String[] args)throws Exception{
        Path dir=Files.createTempDirectory("ood-drop-test-");
        String fileName="a space-é.txt";
        try{dir.resolve(fileName);}catch(InvalidPathException ex){fileName="a space-e.txt";System.out.println("NOTE filesystem encoding cannot represent Unicode filename; ASCII path used (Unicode control text still tested)");}
        Path text=dir.resolve(fileName),binary=dir.resolve("data.bin"),folder=dir.resolve("folder");
        byte[] payload=new byte[2_000_000];for(int i=0;i<payload.length;i++)payload[i]=(byte)i;
        Files.writeString(text,"hello");Files.write(binary,payload);Files.createDirectory(folder);
        try(SwingRenderer r=new SwingRenderer(true)){
            act(r,"create",spec("1"),rec("kind","LIST","id","20","x","8","y","24","cx","100","cy","35","opts","MULTI NOTIFY"),rec("kind","COMBO","id","22","x","8","y","62","cx","80","cy","60","opts","LIST"),rec("kind","EDIT","id","21","x","120","y","24","cx","65","cy","15","opts","MULTILINE"),rec("kind","BUTTON","id","1","x","120","y","62","cx","50","cy","14","opts","DEFAULT"));
            same(act(r,"show","1","NORMAL"),"1");
            JComponent panel=r.componentForTest("1","0"),edit=r.componentForTest("1","21");
            SwingUtilities.invokeAndWait(()->{
                JScrollPane pane=(JScrollPane)edit.getParent().getParent();pane.doLayout();pane.getViewport().doLayout();
            });
            Transferable transfer=files(text.toFile(),folder.toFile(),binary.toFile(),dir.resolve("absent").toFile());
            receive(r,edit,new Point(2,3),transfer,false);same(r.pollEvent("60"),"");
            same(act(r,"sub","1","0","DROPFILES"),"1");
            Point ep=SwingUtilities.convertPoint(edit,2,3,panel);
            receive(r,edit,new Point(2,3),transfer,true);
            String id=event(r,"1","21",ep,2);
            same(act(r,"dropPath",id,"0"),text.toString());same(act(r,"dropName",id,"0"),text.getFileName().toString());
            same(act(r,"dropPath",id,"1"),binary.toString());same(act(r,"dropSize",id,"1"),"2000000");
            ByteArrayOutputStream out=new ByteArrayOutputStream();
            for(int offset=0;offset<payload.length;offset+=FileDrops.MAX_CHUNK)out.write(Base64.getDecoder().decode(act(r,"dropFile",id,"1",""+offset,""+FileDrops.MAX_CHUNK)));
            same(Arrays.equals(out.toByteArray(),payload),true);
            same(act(r,"dropFile",id,"1","2000000","5"),"");same(act(r,"dropSize",id,"2"),"0");same(act(r,"dropPath",id,"-1"),"");
            boolean rejected=false;try{act(r,"dropFile",id,"1","0","786433");}catch(IllegalArgumentException e){rejected=true;}same(rejected,true);
            same(act(r,"dropFree",id),"1");same(act(r,"dropFree",id),"1");same(act(r,"dropPath",id,"0"),"");same(Files.readString(text),"hello");
            receive(r,panel,new Point(1,1),files(folder.toFile()),false);receive(r,panel,new Point(1,1),new StringSelection("not a file"),false);
            receive(r,panel,new Point(1,1),files(text.toFile()),true);String outer=event(r,"1","0",new Point(1,1),1);
            same(o(r,"0","dropFiles","0"),"1");receive(r,panel,new Point(1,1),transfer,false);same(r.pollEvent("70"),"");
            same(o(r,"0","dropFiles","1"),"1");
            // Child without subscription falls through to parent; subscribed child receives its own event.
            act(r,"create",rec("key","2","cx","50","cy","30","x","0","y","0","px","10","py","10","parent","1","fontName","Dialog","fontSize","8"),ctl("STATIC","7","Child",""));
            same(act(r,"show","2","NORMAL"),"1");
            JComponent child=r.componentForTest("2","0"),label=r.componentForTest("2","7");
            Point local=new Point(1,1),parentPoint=SwingUtilities.convertPoint(label,local,panel);
            receive(r,label,local,files(text.toFile()),true);String inherited=event(r,"1","0",parentPoint,1);
            same(op(r,"2","0","dropFiles","1"),"1");Point childPoint=SwingUtilities.convertPoint(label,local,child);
            receive(r,label,local,files(text.toFile()),true);String own=event(r,"2","7",childPoint,1);
            same(act(r,"destroy","2"),"1");same(act(r,"dropPath",own,"0"),"");same(act(r,"dropPath",inherited,"0"),text.toString());
            // File dialog uses real list and combo controls, not a reimplemented file picker.
            same(act(r,"sub","1","20","1"),"1");same(act(r,"sub","1","20","2"),"1");
            for(String name:new String[]{"[..]","[folder]","a space-é.txt","data.bin"})o(r,"20","add",name);
            same(msg(r,"20",0x18B,0,0),"4");
            same(msg(r,"20",0x185,1,2),"0");same(msg(r,"20",0x185,1,3),"0");same(o(r,"20","selItems"),"3 4");same(msg(r,"20",0x190,0,0),"2");
            same(msg(r,"20",0x186,1,0),"1");same(o(r,"20","getText"),"[folder]");
            SwingUtilities.invokeAndWait(()->{
                JList<?> l=(JList<?>)r.componentForTest("1","20");l.setSize(220,120);Rectangle b=l.getCellBounds(1,1);
                MouseEvent click=new MouseEvent(l,MouseEvent.MOUSE_CLICKED,System.currentTimeMillis(),0,b.x+2,b.y+2,2,false,MouseEvent.BUTTON1);
                for(MouseListener listener:l.getMouseListeners())listener.mouseClicked(click);
            });
            cmd(r,"20",2);
            same(msg(r,"20",0x1A0,0,23),"0");same(msg(r,"20",0x1A1,0,0),"23");
            same(msg(r,"20",0x184,0,0),"0");same(msg(r,"20",0x18B,0,0),"0");
            same(o(r,"22","isDropList"),"1");o(r,"22","add","Text");o(r,"22","add","All");
            same(msg(r,"22",0x14E,0,0),"0");same(o(r,"22","getText"),"Text");
            same(act(r,"sub","1","22","1"),"1");same(act(r,"sub","1","22","9"),"1");
            SwingUtilities.invokeAndWait(()->{
                JComboBox<?> c=(JComboBox<?>)r.componentForTest("1","22");same(c.isEditable(),false);
                int height=c.getHeight();same(height<50,true);c.setSelectedIndex(1);
            });
            cmd(r,"22",9);cmd(r,"22",1);
            same(o(r,"22","getText"),"All");same(msg(r,"22",0x14E,0,0),"0");same(r.pollEvent("60"),"");
            same(act(r,"destroy","1"),"1");same(act(r,"dropPath",outer,"0"),"");same(act(r,"dropPath",inherited,"0"),"");
            same(Files.size(binary),2000000L);
        }finally{Files.delete(binary);Files.delete(text);Files.delete(folder);Files.delete(dir);}
        System.out.println("PASS "+checks+" file delivery and file dialog control assertions");
    }
}
