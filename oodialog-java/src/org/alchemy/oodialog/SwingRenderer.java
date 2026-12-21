/*
 * ooDialog for ooRexx/java. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (see ../LICENSE, distributed with this port).
 */
package org.alchemy.oodialog;

import javax.swing.*;
import javax.swing.event.*;
import javax.swing.text.*;
import java.awt.*;
import java.awt.event.*;
import java.awt.image.BufferedImage;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.List;
import java.util.concurrent.*;
import javax.imageio.ImageIO;

/** Renderer at the ooDialog/WASM __ood seam, not an ooDialog implementation. */
public final class SwingRenderer implements AutoCloseable {
    private static final String FS = "\u001f", RS = "\u001e";
    private final Map<String, Dialog> dialogs = new LinkedHashMap<>();
    private final Map<String, String> images = new HashMap<>();
    private final Map<String, BufferedImage> decodedImages = new HashMap<>();
    private final javax.swing.Timer gdiTimer = new javax.swing.Timer(250,e->publishGdi());
    private final BlockingQueue<String> events = new LinkedBlockingQueue<>();
    private final boolean headless;
    private boolean closed;
    private JPopupMenu activePopup;
    public SwingRenderer() { this(Boolean.getBoolean("oodialog.java.headlessTest")); }
    /** Explicit headless mode uses real Swing components without native windows. */
    public SwingRenderer(boolean headless) {
        this.headless = headless;
        gdiTimer.setRepeats(false);
        if (!headless && GraphicsEnvironment.isHeadless())
            throw new IllegalStateException("ooDialog Java requires a display");
    }
    private static final class Dialog {
        final String key;
        final Gdi.Panel panel = new Gdi.Panel();
        final JRootPane root = new JRootPane();
        final Map<String, Control> controls = new LinkedHashMap<>();
        final List<Control> all = new ArrayList<>();
        final Set<String> subs = new HashSet<>();
        JDialog window;
        Dialog parent;
        ButtonGroup group = new ButtonGroup();
        Font font;
        double fx, fy;
        String title, def = "1";
        boolean visible, closeBox = true, enabled = true;
        Dialog(String key) { this.key = key; root.setContentPane(panel); }
    }
    private static final class Control {
        final String id, kind, opts;
        JComponent main, view;
        Views.View advanced;
        String text, cue = "";
        boolean modified, mute, ownerDraw;
        int state, step = 10;
        Control(String id, String kind, String opts, String text) {
            this.id=id; this.kind=kind; this.opts=opts; this.text=text;
        }
    }
    // Each token is x followed by UTF-8 hex; even empty strings survive.
    static String[] unpack(String wire) {
        if (wire.isEmpty()) return new String[0];
        return Arrays.stream(wire.split(" ", -1)).map(v -> {
            if (!v.startsWith("x")) throw new IllegalArgumentException("invalid ooDialog wire token");
            return new String(HexFormat.of().parseHex(v.substring(1)), StandardCharsets.UTF_8);
        }).toArray(String[]::new);
    }
    static String pack(String... args) {
        return String.join(" ", Arrays.stream(args).map(x -> "x"+HexFormat.of().formatHex(x.getBytes(StandardCharsets.UTF_8))).toList());
    }
    private static String at(String[] a, int i) { return i<a.length?a[i]:""; }
    private static int num(String s) { return s.isEmpty()?0:(int)Long.parseLong(s); }
    private static int round(double d) { return (int)Math.round(d); }
    private static String yes(boolean b) { return b?"1":"0"; }
    private static String s(int i) { return Integer.toString(i); }
    private static boolean has(String opts,String word) { return Arrays.asList(opts.toUpperCase(Locale.ROOT).split("\\s+")).contains(word); }
    private static boolean valid(int i,int n) { return i>=0&&i<n; }
    private static UnsupportedOperationException unsupported(String what) {
        return new UnsupportedOperationException("ooDialog Java renderer: "+what);
    }
    private static <T> T edt(Callable<T> fn) {
        if (SwingUtilities.isEventDispatchThread()) {
            try { return fn.call(); } catch(RuntimeException ex) { throw ex; } catch(Exception ex) { throw new IllegalStateException(ex); }
        }
        FutureTask<T> t = new FutureTask<>(fn);
        SwingUtilities.invokeLater(t);
        try { return t.get(); }
        catch(InterruptedException ex) { Thread.currentThread().interrupt(); throw new IllegalStateException(ex); }
        catch(ExecutionException ex) { if(ex.getCause() instanceof RuntimeException r) throw r; throw new IllegalStateException(ex.getCause()); }
    }
    /** BSF uses one fixed public Java signature, with no ambiguity over numeric conversions. */
    public String renderCall(String name,String wire) {
        String[] a=unpack(wire);
        return edt(() -> { if(closed) throw new IllegalStateException("renderer closed"); return dispatch(name,a); });
    }
    /** Called by the Rexx pump, never by Swing's event thread. */
    public String pollEvent(String millis) {
        if (SwingUtilities.isEventDispatchThread()) throw new IllegalStateException("event wait on EDT");
        try {
            String event=events.poll(Math.max(0,Long.parseLong(millis)),TimeUnit.MILLISECONDS);
            return event==null?"":event;
        } catch(InterruptedException e) { Thread.currentThread().interrupt(); throw new IllegalStateException(e); }
    }
    private void fire(String key,String kind,String id,String code,String extra) {
        if(closed)return;
        events.add(String.join(FS,key,kind,id,code,extra));
    }
    private void cmd(Dialog d,Control c,int code,boolean always) {
        if(c.mute || !dialogs.containsKey(d.key)) return;
        if(always || d.subs.contains(c.id+"."+code)||d.subs.contains(c.id+".*")||d.subs.contains("*."+code)||d.subs.contains("*.*"))
            fire(d.key,"CMD",c.id,s(code),"");
    }
    private static Map<String,String> record(String data) {
        String[] a=unpack(data);
        if(a.length%2!=0) throw new IllegalArgumentException("odd record");
        Map<String,String> r=new HashMap<>();
        for(int i=0;i<a.length;i+=2)r.put(a[i].toLowerCase(Locale.ROOT),a[i+1]);
        return r;
    }
    private static String get(Map<String,String> m,String k) {return m.getOrDefault(k,"");}
    private static Font font(String name,String size) {
        if(name.isEmpty()||name.matches("(?i)MS Shell Dlg.*|MS Sans Serif|System"))name=Font.DIALOG;
        return new Font(name,Font.PLAIN,Math.max(1,round((size.isEmpty()?8:Double.parseDouble(size))*96/72)));
    }
    private static FontMetrics metrics(Font f) {
        BufferedImage i=new BufferedImage(1,1,BufferedImage.TYPE_INT_ARGB);
        Graphics2D g=i.createGraphics();
        try {return g.getFontMetrics(f);} finally {g.dispose();}
    }
    private static double fx(FontMetrics m) {return Math.max(.25,Math.floor((m.stringWidth("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz")/26.0+1)/2)/4);}
    private static double fy(FontMetrics m) {return m.getHeight()/8.0;}
    private String create(String[] a) {
        Map<String,String> spec=record(a[0]); String key=get(spec,"key");
        if(dialogs.containsKey(key))throw new IllegalArgumentException("duplicate dialog "+key);
        Dialog d=new Dialog(key); d.title=get(spec,"title"); d.font=font(get(spec,"fontname"),get(spec,"fontsize"));
        FontMetrics fm=metrics(d.font);d.fx=fx(fm);d.fy=fy(fm);
        int w=Math.max(1,round(num(get(spec,"cx"))*d.fx)),h=Math.max(1,round(num(get(spec,"cy"))*d.fy));
        d.panel.setFont(d.font); d.panel.setPreferredSize(new Dimension(w,h));d.panel.setSize(w,h);
        String parent=get(spec,"parent"),opts=get(spec,"opts");
        if(!parent.isEmpty()){d.parent=dialogs.get(parent);if(d.parent==null)throw new IllegalArgumentException("unknown parent "+parent);}
        dialogs.put(key,d);
        try {
            for(int i=1;i<a.length;i++)add(d,record(a[i]));
            if(d.parent!=null){
                d.root.setBounds(num(get(spec,"px")),num(get(spec,"py")),w,h);
                d.parent.panel.add(d.root); d.root.setVisible(false);
            } else if(!headless) {
                Window owner=KeyboardFocusManager.getCurrentKeyboardFocusManager().getActiveWindow();
                d.window=new JDialog(owner,d.title, "1".equals(get(spec,"modeless"))?DialogModality.MODELESS:DialogModality.MODAL);
                d.window.setDefaultCloseOperation(WindowConstants.DO_NOTHING_ON_CLOSE);
                d.window.setContentPane(d.panel);d.window.setResizable(has(opts,"THICKFRAME"));
                d.window.addWindowListener(new WindowAdapter(){@Override public void windowClosing(WindowEvent e){if(d.closeBox)fire(key,"CMD","2","0","");}});
                d.window.pack();
                if(has(opts,"CENTER"))d.window.setLocationRelativeTo(owner);
                else d.window.setLocation(round(num(get(spec,"x"))*d.fx),round(num(get(spec,"y"))*d.fy));
            }
            JRootPane root=root(d);
            root.getInputMap(JComponent.WHEN_IN_FOCUSED_WINDOW).put(KeyStroke.getKeyStroke(KeyEvent.VK_ESCAPE,0),"cancel");
            root.getActionMap().put("cancel",new AbstractAction(){public void actionPerformed(ActionEvent e){fire(key,"CMD","2","0","");}});
            root.getInputMap(JComponent.WHEN_IN_FOCUSED_WINDOW).put(KeyStroke.getKeyStroke(KeyEvent.VK_ENTER,0),"default");
            root.getActionMap().put("default",new AbstractAction(){public void actionPerformed(ActionEvent e){fire(key,"CMD",d.def,"0","");}});
            defaultButton(d);
            return d.fx+" "+d.fy+" "+w+" "+h;
        } catch(RuntimeException e){destroy(d);throw e;}
    }
    private static final class DialogModality {
        static final java.awt.Dialog.ModalityType MODELESS=java.awt.Dialog.ModalityType.MODELESS;
        static final java.awt.Dialog.ModalityType MODAL=java.awt.Dialog.ModalityType.APPLICATION_MODAL;
    }
    private static JRootPane root(Dialog d){return d.window==null?d.root:d.window.getRootPane();}
    private static void defaultButton(Dialog d){Control c=d.controls.get(d.def);root(d).setDefaultButton(c!=null&&c.main instanceof JButton b?b:null);}
    private static String label(String v){return v.replace("&&","\u0000").replace("&","").replace("\u0000","&");}
    private void add(Dialog d,Map<String,String> r) {
        Control c=new Control(get(r,"id"),get(r,"kind").toUpperCase(Locale.ROOT),get(r,"opts"),get(r,"text"));
        if(has(c.opts,"GROUP"))d.group=new ButtonGroup();
        switch(c.kind) {
            case "BUTTON" -> c.main=new Gdi.BitmapButton(label(c.text));
            case "CHECK" -> c.main=new JCheckBox(label(c.text));
            case "RADIO" -> {JRadioButton b=new JRadioButton(label(c.text)); d.group.add(b);c.main=b;}
            case "STATIC","IMAGE" -> {JLabel l=new JLabel(label(c.text));if(has(c.opts,"CENTER"))l.setHorizontalAlignment(SwingConstants.CENTER);else if(has(c.opts,"RIGHT"))l.setHorizontalAlignment(SwingConstants.RIGHT);c.main=l;}
            case "GROUP" -> {JPanel p=new JPanel();p.setOpaque(false);p.setBorder(BorderFactory.createTitledBorder(label(c.text)));c.main=p;}
            case "FRAME" -> {JPanel p=new JPanel();p.setOpaque(false);p.setBorder(BorderFactory.createLineBorder(Color.GRAY));c.main=p;}
            case "EDIT" -> {JTextComponent t=has(c.opts,"MULTILINE")?new JTextArea(c.text):has(c.opts,"PASSWORD")?new JPasswordField(c.text):new JTextField(c.text);
                t.setEditable(!has(c.opts,"READONLY"));c.main=t;if(t instanceof JTextArea)c.view=new JScrollPane(t);
                t.getDocument().addDocumentListener(new DocumentListener(){public void insertUpdate(DocumentEvent e){change();}public void removeUpdate(DocumentEvent e){change();}public void changedUpdate(DocumentEvent e){change();}private void change(){if(!c.mute){c.modified=true;cmd(d,c,0x400,false);cmd(d,c,0x300,false);}}});}
            case "LIST" -> {JList<String> l=new JList<>(new DefaultListModel<>());l.setSelectionMode(has(c.opts,"MULTIPLESEL")||has(c.opts,"EXTENDEDSEL")?ListSelectionModel.MULTIPLE_INTERVAL_SELECTION:ListSelectionModel.SINGLE_SELECTION);c.main=l;c.view=new JScrollPane(l);l.addListSelectionListener(e->{if(!e.getValueIsAdjusting())cmd(d,c,1,false);});}
            case "COMBO" -> {JComboBox<String> b=new JComboBox<>();b.setEditable(!has(c.opts,"DROPDOWNLIST"));c.main=b;b.addActionListener(e->cmd(d,c,1,false));}
            case "LISTVIEW","TREEVIEW","TAB" -> {
                c.advanced=Views.create(c.kind,c.opts,(code,extra)->{if(dialogs.containsKey(d.key)&&d.subs.contains(c.id+"."+code))fire(d.key,"NOTIFY",c.id,code,extra);});
                c.main=c.advanced.main();c.view=c.advanced.component();
            }
            case "PROGRESS" -> c.main=new JProgressBar(0,100);
            case "TRACKBAR" -> c.main=new JSlider(0,100,0);
            case "SCROLLBAR" -> c.main=new JScrollBar(has(c.opts,"VERTICAL")?SwingConstants.VERTICAL:SwingConstants.HORIZONTAL,0,0,0,100);
            default -> throw unsupported("control "+c.kind);
        }
        if(c.view==null)c.view=c.main;
        c.main.setFont(d.font);c.view.setFont(d.font);c.main.setEnabled(!has(c.opts,"DISABLED"));c.view.setVisible(!has(c.opts,"HIDDEN"));
        if(c.main instanceof AbstractButton b){b.addActionListener(e->{if(has(c.opts,"3STATE")){c.state=(c.state+1)%3;b.setSelected(c.state!=0);}cmd(d,c,0,true);});if(has(c.opts,"DEFAULT"))d.def=c.id;}
        c.main.addFocusListener(new FocusAdapter(){public void focusGained(FocusEvent e){if(c.main instanceof AbstractButton)cmd(d,c,6,false);else if(c.kind.equals("EDIT"))cmd(d,c,0x100,false);}public void focusLost(FocusEvent e){if(c.main instanceof AbstractButton)cmd(d,c,7,false);else if(c.kind.equals("EDIT"))cmd(d,c,0x200,false);}});
        c.view.setBounds(round(num(get(r,"x"))*d.fx),round(num(get(r,"y"))*d.fy),Math.max(1,round(num(get(r,"cx"))*d.fx)),Math.max(1,round(num(get(r,"cy"))*d.fy)));
        d.panel.add(c.view);d.all.add(c);if(!c.id.equals("-1"))d.controls.put(c.id,c);
        defaultButton(d);d.panel.revalidate();d.panel.repaint();
    }
    private void destroy(Dialog d){
        for(Dialog child:new ArrayList<>(dialogs.values()))if(child.parent==d)destroy(child);
        dialogs.remove(d.key);events.removeIf(e->e.startsWith(d.key+FS));d.visible=false;
        if(d.window!=null)d.window.dispose();else if(d.parent!=null)d.parent.panel.remove(d.root);
    }
    private String show(Dialog d,String how){
        d.visible=!has(how,"HIDE");
        if(d.window!=null){if(!d.visible)d.window.setVisible(false);else SwingUtilities.invokeLater(()->{if(d.visible&&dialogs.containsKey(d.key))d.window.setVisible(true);});}
        else if(d.parent!=null)d.root.setVisible(d.visible);
        return "1";
    }
    private String dispatch(String name,String[] a){
        String key=at(a,0),id=at(a,1);
        switch(name){
            case "create":return create(a);
            case "measure": {FontMetrics f=metrics(font(id,at(a,2)));int w=f.stringWidth(key),h=f.getHeight();return (int)Math.ceil(w/fx(f))+" "+(int)Math.ceil(h/fy(f))+" "+w+" "+h+" "+fx(f)+" "+fy(f);}
            case "screen": {Dimension z=headless?new Dimension(1024,768):Toolkit.getDefaultToolkit().getScreenSize();return z.width+" "+z.height;}
            case "image":images.put(key,id);decodedImages.remove(key);return "1";
            case "gdiShow":return s(publishGdi());
            case "gdiBatch":return batch(key);
            case "hasImage":return yes(images.containsKey(key));
            case "topDialog": {String last="";for(Dialog d:dialogs.values())if(d.visible&&d.parent==null)last=d.key;return last;}
            case "msgBox":return box(a);
            case "popupMenu":return popup(a);
        }
        Dialog d=dialogs.get(key);
        if(d==null)return name.equals("op")?"":"0";
        Control c=d.controls.get(id);
        return switch(name){
            case "addControl" -> {add(d,record(id));yield "1";}
            case "show" -> show(d,id);
            case "destroy" -> {destroy(d);yield "1";}
            case "sub" -> {d.subs.add(id+"."+at(a,2));yield "1";}
            case "setMenu" -> {
                JMenuBar bar=Menus.bar(id,selected->{if(dialogs.containsKey(d.key))fire(d.key,"CMD",selected,"0","");});
                root(d).setJMenuBar(bar.getMenuCount()==0&&bar.getComponentCount()==0?null:bar);
                if(d.window!=null)d.window.pack();
                yield "1";
            }
            case "op" -> id.equals("0")||c!=null?op(d,c,at(a,2),at(a,3),at(a,4),at(a,5)):at(a,2).equals("exists")?"0":"";
            case "msg" -> c==null?"0":msg(d,c,num(at(a,2)),num(at(a,3)),num(at(a,4)));
            default -> throw unsupported("call "+name);
        };
    }
    private BufferedImage decodeImage(String key){
        if(!images.containsKey(key))return null;
        return decodedImages.computeIfAbsent(key,k->{
            String data=images.get(k);int split=data.indexOf(',');
            if(split<0||!data.substring(0,split).contains(";base64"))throw unsupported("image encoding");
            try{
                BufferedImage img=ImageIO.read(new ByteArrayInputStream(Base64.getDecoder().decode(data.substring(split+1))));
                if(img==null)throw unsupported("image format");return img;
            }catch(IOException e){throw new IllegalArgumentException("invalid image",e);}
        });
    }
    private String gdi(Dialog d,Control c,String verb,String values,String style){
        Gdi.Surface surface=d.panel.surface(c==null?d.panel:c.view);
        if(verb.equals("ownerDraw")&&c!=null){
            c.ownerDraw=true;
            if(c.main instanceof AbstractButton b)b.setText("");
            else if(c.main instanceof JLabel l)l.setText("");
            else c.main.setForeground(new Color(0,0,0,0));
        }
        String result=surface.draw(verb,values,style,d.font,this::decodeImage);
        if(surface.dirty&&!gdiTimer.isRunning())gdiTimer.start();
        return result;
    }
    private String batch(String batch){
        int count=0;
        for(String call:batch.split(RS,-1)){
            String[] f=call.split("\u001d",-1);
            if(f.length<5)continue;
            Dialog d=dialogs.get(f[0]);if(d==null)continue;
            Control c=d.controls.get(f[1]);
            if(c!=null||f[1].equals("0"))gdi(d,c,f[2],f[3],f[4]);
            count++;
        }
        return s(count);
    }
    private int publishGdi(){
        gdiTimer.stop();int count=0;
        for(Dialog d:dialogs.values())count+=d.panel.publish();
        return count;
    }
    // Render the actual Swing component tree, including published GDI fronts.
    BufferedImage snapshotForTest(String key){
        return edt(()->{
            Gdi.Panel p=dialogs.get(key).panel;
            BufferedImage img=new BufferedImage(p.getWidth(),p.getHeight(),BufferedImage.TYPE_INT_ARGB);
            Graphics2D g=img.createGraphics();try{p.paint(g);}finally{g.dispose();}return img;
        });
    }
    private String popup(String[] a){
        if(headless)throw unsupported("popup menu without display");
        if(activePopup!=null)activePopup.setVisible(false);
        String token=at(a,0);
        Window win=KeyboardFocusManager.getCurrentKeyboardFocusManager().getActiveWindow();
        if(win==null||!win.isShowing())throw new IllegalStateException("popup menu needs an active dialog");
        JPopupMenu pop=Menus.popup(at(a,3),chosen->fire("-"+token,"MSGBOX",token,chosen,""));
        activePopup=pop;
        Point point=new Point(num(at(a,1)),num(at(a,2)));
        SwingUtilities.convertPointFromScreen(point,win);
        pop.show(win,point.x,point.y);
        return "1";
    }
    private String box(String[] a){
        if(headless)throw unsupported("message box without display");
        String token=at(a,0);
        String[] names;int[] ids;
        switch(at(a,3).toUpperCase(Locale.ROOT)){
            case "OKCANCEL":names=new String[]{"OK","Cancel"};ids=new int[]{1,2};break;
            case "YESNO":names=new String[]{"Yes","No"};ids=new int[]{6,7};break;
            case "YESNOCANCEL":names=new String[]{"Yes","No","Cancel"};ids=new int[]{6,7,2};break;
            case "RETRYCANCEL":names=new String[]{"Retry","Cancel"};ids=new int[]{4,2};break;
            case "ABORTRETRYIGNORE":names=new String[]{"Abort","Retry","Ignore"};ids=new int[]{3,4,5};break;
            case "CANCELTRYCONTINUE":names=new String[]{"Cancel","Try Again","Continue"};ids=new int[]{2,10,11};break;
            default:names=new String[]{"OK"};ids=new int[]{1};
        }
        int icon=switch(at(a,4).toUpperCase(Locale.ROOT)){case "ERROR","HAND","STOP"->JOptionPane.ERROR_MESSAGE;case "WARNING","EXCLAMATION"->JOptionPane.WARNING_MESSAGE;case "QUESTION"->JOptionPane.QUESTION_MESSAGE;case "INFORMATION","ASTERISK"->JOptionPane.INFORMATION_MESSAGE;default->JOptionPane.PLAIN_MESSAGE;};
        SwingUtilities.invokeLater(()->{int n=JOptionPane.showOptionDialog(KeyboardFocusManager.getCurrentKeyboardFocusManager().getActiveWindow(),at(a,1),at(a,2),JOptionPane.DEFAULT_OPTION,icon,null,names,names[0]);int answer=n>=0?ids[n]:Arrays.stream(ids).anyMatch(i->i==2)?2:ids[0];fire("-"+token,"MSGBOX",token,s(answer),"");});
        return "1";
    }
    private static String text(Control c){
        if(c.main instanceof JTextComponent t)return t.getText();
        if(c.main instanceof JList<?> l)return Objects.toString(l.getSelectedValue(),"");
        if(c.main instanceof JComboBox<?> b)return Objects.toString(b.isEditable()?b.getEditor().getItem():b.getSelectedItem(),"");
        return c.text;
    }
    private void setText(Dialog d,Control c,String a){
        c.text=a;
        if(c.main instanceof JTextComponent t){c.mute=true;try{t.setText(a);t.setCaretPosition(0);}finally{c.mute=false;}cmd(d,c,0x400,false);cmd(d,c,0x300,false);}
        else if(c.main instanceof AbstractButton b)b.setText(c.ownerDraw?"":label(a));
        else if(c.main instanceof JLabel l)l.setText(c.ownerDraw?"":label(a));
        else if(c.main instanceof JComboBox<?> b)b.setSelectedItem(a);
        else if(c.kind.equals("GROUP"))c.main.setBorder(BorderFactory.createTitledBorder(label(a)));
        else throw unsupported("setText "+c.kind);
    }
    private static String rect(Component c,boolean client){Rectangle r=c.getBounds();if(client)return "0 0 "+r.width+" "+r.height;Point p=c.isShowing()?c.getLocationOnScreen():r.getLocation();return p.x+" "+p.y+" "+(p.x+r.width)+" "+(p.y+r.height);}
    private String op(Dialog d,Control c,String name,String a,String b,String z){
        JComponent m=c==null?d.panel:c.main,v=c==null?d.panel:c.view;
        if(c!=null&&c.advanced!=null){
            String prefix=switch(c.kind){case "LISTVIEW"->"lv.";case "TREEVIEW"->"tv.";default->"tab.";};
            if(name.startsWith(prefix))return c.advanced.op(name.substring(prefix.length()),a,b,z);
        }
        switch(name){
            case "exists":return "1";
            case "kind":return c==null?"":c.kind;
            case "getText":return c==null?d.title:text(c);
            case "setText":if(c==null){d.title=a;if(d.window!=null)d.window.setTitle(a);}else setText(d,c,a);return "1";
            case "show":if(c==null)return show(d,"NORMAL");v.setVisible(true);return "1";
            case "hide":if(c==null)return show(d,"HIDE");v.setVisible(false);return "1";
            case "isVisible":return yes(c==null?d.visible:v.isVisible());
            case "enable":if(c==null){d.enabled=!a.equals("0");if(d.window!=null)d.window.setEnabled(d.enabled);}else m.setEnabled(!a.equals("0"));return "1";
            case "isEnabled":return yes(c==null?d.enabled:m.isEnabled());
            case "focus":m.requestFocusInWindow();return "1";
            case "focusId":for(Control k:d.all)if(k.main.isFocusOwner())return k.id;return "0";
            case "rect":return rect(c==null&&d.window!=null?d.window:v,false);
            case "clientRect":return rect(v,true);
            case "origin":Point p=d.panel.isShowing()?d.panel.getLocationOnScreen():d.panel.getLocation();return p.x+" "+p.y+" 1";
            case "move":if(c==null&&d.window!=null)d.window.setLocation(num(a),num(b));else v.setLocation(num(a),num(b));return "1";
            case "size":if(c==null&&d.window!=null)d.window.setSize(num(a),num(b));else v.setSize(num(a),num(b));return "1";
            case "top":if(d.window!=null)d.window.toFront();return "1";
            case "closeBox":d.closeBox=!a.equals("0");return "1";
            case "default":d.def=a;defaultButton(d);return "1";
            case "tabStop":m.setFocusable(a.equals("1"));return "1";
            case "tab":if(a.equals("1"))KeyboardFocusManager.getCurrentKeyboardFocusManager().focusNextComponent();else KeyboardFocusManager.getCurrentKeyboardFocusManager().focusPreviousComponent();return "1";
            case "textSize":FontMetrics f=m.getFontMetrics(m.getFont());return f.stringWidth(a)+" "+f.getHeight();
            case "idealSize":Dimension sz=m.getPreferredSize();return sz.width+" "+sz.height;
            case "rowHeight":if(m instanceof JTable t)return s(t.getRowHeight());if(m instanceof JTree t)return s(t.getRowHeight()>0?t.getRowHeight():t.getFontMetrics(t.getFont()).getHeight());if(m instanceof JList<?> l)return s(l.getFixedCellHeight()>0?l.getFixedCellHeight():l.getFontMetrics(l.getFont()).getHeight());break;
            case "scrollPos":if(v instanceof JScrollPane pane){JScrollBar bar=a.equals("H")?pane.getHorizontalScrollBar():pane.getVerticalScrollBar();int old=bar.getValue();if(!b.isEmpty())bar.setValue(num(b));return s(old);}break;
            case "color":if(!a.isEmpty()){m.setBackground(Color.decode(a));m.setOpaque(true);}if(!b.isEmpty())m.setForeground(Color.decode(b));return "1";
            case "pointFont":m.setFont(font(a,b).deriveFont((z.contains("B")?Font.BOLD:0)|(z.contains("I")?Font.ITALIC:0)));return "1";
            case "childAt":for(int i=d.all.size()-1;i>=0;i--){Control k=d.all.get(i);if(!k.id.equals("-1")&&k.view.isVisible()&&k.view.getBounds().contains(num(a),num(b)))return k.id;}return "0";
            case "sel":if(m instanceof JTextComponent t)return (t.getSelectionStart()+1)+" "+(t.getSelectionEnd()+1);break;
            case "replaceSel":if(m instanceof JTextComponent t){t.replaceSelection(a);return "1";}break;
            case "line":if(m instanceof JTextComponent t){String[] lines=t.getText().split("\n",-1);int n=num(a)-1;return valid(n,lines.length)?lines[n]:"";}break;
            case "cue":c.cue=a;m.setToolTipText(a);return "1";
            case "getCue":return c.cue;
            case "add":return s(insert(c,-1,a));
            case "insert":return s(insert(c,num(a),b));
            case "itemText":List<String> items=items(c);return valid(num(a),items.size())?items.get(num(a)):"";
            case "find":return s(find(c,a,num(b),z.equals("1")));
            case "selectText":int i=find(c,a,-1,false);select(c,i);return s(i);
            case "selItems":if(m instanceof JList<?> l)return String.join(" ",Arrays.stream(l.getSelectedIndices()).mapToObj(n->s(n+1)).toList());break;
            case "isDropList":if(m instanceof JComboBox<?> cb)return yes(!cb.isEditable());break;
            case "gdi": return gdi(d,c,a,b,z);
            case "backdrop": {
                BufferedImage image=decodeImage(a);if(image==null)return "0";
                if(c!=null)throw unsupported("control backdrop");
                d.panel.backdrop=image;d.panel.stretch=has(b,"STRETCH");d.panel.tile=has(b,"TILE")||b.isEmpty();
                d.panel.repaint();return "1";
            }
            case "image":if(m instanceof JLabel l){
                BufferedImage image=decodeImage(a);if(image==null){l.setIcon(null);return "0";}
                l.setIcon(has(b,"STRETCH")?new Gdi.StretchIcon(image,l):new ImageIcon(image));return "1";
            }break;
            case "bitmap":if(m instanceof Gdi.BitmapButton button){
                String[] keys=b.split(FS,-1);
                button.setBitmaps(decodeImage(a),decodeImage(at(keys,0)),decodeImage(at(keys,1)),decodeImage(at(keys,2)),has(z,"STRETCH"),has(z,"FRAME"));
                c.ownerDraw=true;return "1";
            }break;
            case "bitmapPos":if(m instanceof Gdi.BitmapButton button){button.position=new Point(num(a),num(b));button.repaint();return "1";}break;
        }
        throw unsupported("op "+name+" on "+(c==null?"dialog":c.kind));
    }
    @SuppressWarnings("unchecked") private static DefaultListModel<String> list(Control c){return (DefaultListModel<String>)((JList<?>)c.main).getModel();}
    @SuppressWarnings("unchecked") private static JComboBox<String> combo(Control c){return (JComboBox<String>)c.main;}
    private static List<String> items(Control c){if(c.main instanceof JList<?>)return Collections.list(list(c).elements());if(c.main instanceof JComboBox<?> b){List<String> r=new ArrayList<>();for(int i=0;i<b.getItemCount();i++)r.add(b.getItemAt(i).toString());return r;}throw unsupported("list operation "+c.kind);}
    private static int insert(Control c,int i,String text){List<String> all=items(c);if(has(c.opts,"SORT")){i=0;while(i<all.size()&&all.get(i).compareToIgnoreCase(text)<=0)i++;}else if(i<0||i>all.size())i=all.size();
        c.mute=true;try{if(c.main instanceof JList<?>)list(c).add(i,text);else {JComboBox<String> b=combo(c);int sel=b.getSelectedIndex();b.insertItemAt(text,i);if(sel<0)b.setSelectedIndex(-1);}}finally{c.mute=false;}return i;}
    private static int find(Control c,String text,int start,boolean exact){List<String> l=items(c);String wanted=text.toLowerCase(Locale.ROOT);for(int n=0;n<l.size();n++){int k=Math.floorMod(start+1+n,l.size());String v=l.get(k).toLowerCase(Locale.ROOT);if(exact?v.equals(wanted):v.startsWith(wanted))return k;}return -1;}
    private static int selected(Control c){return c.main instanceof JList<?> l?l.getSelectedIndex():combo(c).getSelectedIndex();}
    private static int select(Control c,int i){i=valid(i,items(c).size())?i:-1;c.mute=true;try{if(c.main instanceof JList<?> l)l.setSelectedIndex(i);else combo(c).setSelectedIndex(i);}finally{c.mute=false;}return i;}
    private String msg(Dialog d,Control c,int n,int w,int l){
        if(c.advanced!=null)return c.advanced.msg(n,w,l);
        if(c.main instanceof AbstractButton b)return switch(n){
            case 0xF5->{b.doClick(0);yield "0";}
            case 0xF0->s(has(c.opts,"3STATE")?c.state:b.isSelected()?1:0);
            case 0xF1->{c.state=w;b.setSelected(w!=0);yield "0";}
            case 0xF2->s((b.isSelected()?1:0)|(b.getModel().isPressed()?4:0)|(b.isFocusOwner()?8:0));
            case 0xF3->{b.getModel().setPressed(w!=0);yield "0";}
            default->throw unsupported("button message "+n);
        };
        if(c.main instanceof JTextComponent t)return switch(n){
            case 0xB1->{int len=t.getDocument().getLength();t.select(Math.max(0,Math.min(w,len)),l<0?len:Math.min(l,len));yield "1";}
            case 0xB8->yes(c.modified);
            case 0xB9->{c.modified=w!=0;yield "0";}
            case 0xBA->s(t.getText().split("\n",-1).length);
            case 0xCF->{t.setEditable(w==0);yield "1";}
            case 0x303->{t.replaceSelection("");yield "0";}
            default->throw unsupported("edit message "+n);
        };
        if(c.main instanceof JList<?>||c.main instanceof JComboBox<?>){
            boolean lb=c.main instanceof JList<?>;int count=items(c).size();
            if(n==(lb?0x188:0x147))return s(selected(c));
            if(n==(lb?0x186:0x14E))return s(select(c,w));
            if(n==(lb?0x18B:0x146))return s(count);
            if(n==(lb?0x182:0x144)){if(!valid(w,count))return "-1";c.mute=true;try{if(lb)list(c).remove(w);else combo(c).removeItemAt(w);}finally{c.mute=false;}return s(count-1);}
            if(n==(lb?0x184:0x14B)){c.mute=true;try{if(lb)list(c).clear();else combo(c).removeAllItems();}finally{c.mute=false;}return "0";}
            if(lb&&n==0x190)return s(((JList<?>)c.main).getSelectedIndices().length);
            if(lb&&n==0x187)return yes(((JList<?>)c.main).isSelectedIndex(w));
            if(lb&&n==0x185){JList<?> j=(JList<?>)c.main;c.mute=true;try{if(l<0){if(w!=0&&count>0)j.setSelectionInterval(0,count-1);else j.clearSelection();}else if(w!=0)j.addSelectionInterval(l,l);else j.removeSelectionInterval(l,l);}finally{c.mute=false;}return "0";}
            throw unsupported("list/combo message "+n);
        }
        if(c.main instanceof JProgressBar p){int old=p.getValue();return switch(n){
            case 0x401->{p.setMinimum(l&65535);p.setMaximum(l>>>16);yield "0";}
            case 0x406->{p.setMinimum(w);p.setMaximum(l);yield "0";}
            case 0x407->s(w!=0?p.getMinimum():p.getMaximum());
            case 0x402->{p.setValue(w);yield s(old);}
            case 0x403->{p.setValue(old+w);yield s(old);}
            case 0x404->{int prev=c.step;c.step=w;yield s(prev);}
            case 0x405->{int value=old+c.step;if(value>p.getMaximum())value=p.getMinimum()+value-p.getMaximum();p.setValue(value);yield s(old);}
            case 0x408->s(old);
            default->throw unsupported("progress message "+n);
        };}
        throw unsupported("message "+n+" on "+c.kind);
    }
    @Override public void close(){edt(()->{for(Dialog d:new ArrayList<>(dialogs.values()))if(dialogs.containsKey(d.key))destroy(d);if(activePopup!=null)activePopup.setVisible(false);activePopup=null;gdiTimer.stop();events.clear();images.clear();decodedImages.clear();closed=true;return null;});}
}
