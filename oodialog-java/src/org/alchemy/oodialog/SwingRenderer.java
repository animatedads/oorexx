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
import java.awt.datatransfer.Transferable;
import java.nio.file.Path;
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
    private final FileDrops drops;
    private final Delivery delivery;
    private boolean closed;
    private JPopupMenu activePopup;
    private final ToolTips toolTips=new ToolTips(this::fire);
    private final Set<Integer> keysDown=new HashSet<>();
    private final KeyEventDispatcher keyDispatcher=this::routeKey;
    private final AWTEventListener mouseListener=e->{if(e instanceof MouseEvent m)routeMouse(m);};
    private final Map<String,Long> lastMove=new HashMap<>();
    private final Map<String,javax.swing.Timer> hoverTimers=new HashMap<>();
    private Target capture;
    private Point pointer=new Point();
    private int mouseButtons;
    private String cursorName="";
    private Dialog active;
    private record Target(Dialog dialog,Control control){
        String id(){return control==null?"0":control.id;}
        JComponent host(){return control==null?dialog.panel:control.view;}
        String handle(){return dialog.key+" "+id();}
    }
    public SwingRenderer() { this(Boolean.getBoolean("oodialog.java.headlessTest")); }
    /** Explicit headless mode uses real Swing components without native windows. */
    public SwingRenderer(boolean headless) {
        this.headless = headless;
        // dev32: made ready before there is a window.  Else, if the program's side is the first to use the class just as the
        // pointer enters a window, Java's event thread and its X11 thread wait for each other for ever (seen once, Java 21).
        if(!headless)try{Class.forName("java.awt.event.MouseEvent");}catch(ClassNotFoundException impossible){throw new IllegalStateException(impossible);}
        delivery=new Delivery(headless);
        drops=new FileDrops(headless,new FileDrops.Receiver(){
            public boolean accepts(Component host,Point point){return dropTarget(host,point)!=null;}
            public boolean receive(Component host,Point point,Transferable data){return receiveDrop(host,point,data);}
        });
        gdiTimer.setRepeats(false);
        if (!headless && GraphicsEnvironment.isHeadless())
            throw new IllegalStateException("ooDialog Java requires a display");
        if(!headless)edt(()->{
            KeyboardFocusManager.getCurrentKeyboardFocusManager().addKeyEventDispatcher(keyDispatcher);
            Toolkit.getDefaultToolkit().addAWTEventListener(mouseListener,AWTEvent.MOUSE_EVENT_MASK|AWTEvent.MOUSE_MOTION_EVENT_MASK|AWTEvent.MOUSE_WHEEL_EVENT_MASK);
            return null;
        });
    }
    private static final class Dialog {
        final String key;
        final Gdi.Panel panel = new Gdi.Panel();
        final JRootPane root = new JRootPane();
        final Map<String, Control> controls = new LinkedHashMap<>();
        final List<Control> all = new ArrayList<>();
        final Set<String> subs = new HashSet<>(), mouseSubs=new HashSet<>();
        final Map<String,List<String>> pages=new LinkedHashMap<>();
        ResizeRules resizeRules;
        Dimension lastSize;
        Point lastPosition;
        javax.swing.Timer endTimer;
        boolean programmaticGeometry;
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
        RasterIcons buttonIcons;String ilAlign="LEFT";Insets ilMargin=new Insets(0,0,0,0);
        String text, cue = "";
        boolean modified, mute, ownerDraw,grandChild,gcTab;
        Control parentCtl;int[] tabStops;final List<Integer> optionIds=new ArrayList<>();int nextOption;
        StandardControls.Limit textLimit;int horizontalExtent;
        int state, step = 10, line=1, page=20, selStart, selEnd;
        int scrollPosition,scrollLast;boolean scrollDragged;int ccVersion=6,tickFrequency=1;boolean unicode=true,pageSet,trackKey;final List<Integer> ticks=new ArrayList<>();
        boolean adjusting;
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
    /* (dev23, Claude (Fable 5.2)) The call winsystm.cls's WindowsClipboard makes on a renderer:
       get: the text, "" for none; set TEXT and empty: "0" done, as rxwinsys; has: "1" or "0".
       The system clipboard; where there is none (a headless JVM) the renderer keeps the text itself. */
    private String ownClip=null;
    private String clipboard(String op,String text) {
        java.awt.datatransfer.Clipboard cb=null;
        if(!headless)try{cb=Toolkit.getDefaultToolkit().getSystemClipboard();}catch(RuntimeException e){cb=null;}
        switch(op) {
            case "set": ownClip=text; if(cb!=null)try{cb.setContents(new java.awt.datatransfer.StringSelection(text),null);}catch(RuntimeException e){} return "0";
            case "empty": ownClip=null; if(cb!=null)try{cb.setContents(new java.awt.datatransfer.StringSelection(""),null);}catch(RuntimeException e){} return "0";
            case "get": case "has": {
                String t=ownClip;
                if(cb!=null)try{ if(cb.isDataFlavorAvailable(java.awt.datatransfer.DataFlavor.stringFlavor)){t=(String)cb.getData(java.awt.datatransfer.DataFlavor.stringFlavor);if(t.isEmpty()&&ownClip==null)t=null;} else t=null; }catch(Exception e){t=ownClip;}
                return op.equals("get")?(t==null?"":t):yes(t!=null&&!t.isEmpty());
            }
            default: throw unsupported("clipboard "+op);
        }
    }
    private String create(String[] a) {
        Map<String,String> spec=record(a[0]); String key=get(spec,"key");
        if(dialogs.containsKey(key))throw new IllegalArgumentException("duplicate dialog "+key);
        Dialog d=new Dialog(key); d.title=get(spec,"title"); d.font=font(get(spec,"fontname"),get(spec,"fontsize"));
        FontMetrics fm=metrics(d.font);d.fx=fx(fm);d.fy=fy(fm);
        int w=Math.max(1,round(num(get(spec,"cx"))*d.fx)),h=Math.max(1,round(num(get(spec,"cy"))*d.fy));
        d.panel.setLocation(round(num(get(spec,"x"))*d.fx),round(num(get(spec,"y"))*d.fy));d.panel.setFont(d.font); d.panel.setPreferredSize(new Dimension(w,h));d.panel.setSize(w,h);
        String parent=get(spec,"parent"),opts=get(spec,"opts");
        if(!parent.isEmpty()){d.parent=dialogs.get(parent);if(d.parent==null)throw new IllegalArgumentException("unknown parent "+parent);}
        dialogs.put(key,d);
        try {
            for(int i=1;i<a.length;i++)add(d,record(a[i]));
            if(d.parent!=null){
                d.root.setBounds(num(get(spec,"px")),num(get(spec,"py")),w,h);
                d.root.setName("ood-child");   // dev24: a child dialog is named as the page names it, for tests that read Swing's tree
                d.parent.panel.add(d.root);d.parent.panel.setComponentZOrder(d.root,0);d.root.setVisible(false);d.root.doLayout();d.root.getLayeredPane().doLayout();
            } else if(!headless) {
                Window owner=KeyboardFocusManager.getCurrentKeyboardFocusManager().getActiveWindow();
                d.window=new JDialog(owner,d.title, "1".equals(get(spec,"modeless"))?DialogModality.MODELESS:DialogModality.MODAL);
                d.window.setDefaultCloseOperation(WindowConstants.DO_NOTHING_ON_CLOSE);
                d.window.setContentPane(d.panel);d.window.setResizable(has(opts,"THICKFRAME"));
                d.window.addWindowListener(new WindowAdapter(){
                    @Override public void windowClosing(WindowEvent e){if(d.closeBox)fire(key,"CMD","2","0","");}
                    @Override public void windowActivated(WindowEvent e){activate(d,"ACTIVE");}
                    @Override public void windowDeactivated(WindowEvent e){keysDown.clear();mouseButtons=0;}
                });
                d.window.pack();
                if(has(opts,"CENTER"))d.window.setLocationRelativeTo(owner);
                else d.window.setLocation(round(num(get(spec,"x"))*d.fx),round(num(get(spec,"y"))*d.fy));
            }
            JRootPane root=root(d);
            root.getInputMap(JComponent.WHEN_IN_FOCUSED_WINDOW).put(KeyStroke.getKeyStroke(KeyEvent.VK_ESCAPE,0),"cancel");
            root.getActionMap().put("cancel",new AbstractAction(){public void actionPerformed(ActionEvent e){fire(key,"CMD","2","0","");}});
            root.getInputMap(JComponent.WHEN_IN_FOCUSED_WINDOW).put(KeyStroke.getKeyStroke(KeyEvent.VK_ENTER,0),"default");
            root.getActionMap().put("default",new AbstractAction(){public void actionPerformed(ActionEvent e){fire(key,"CMD",d.def,"0","");}});
            defaultButton(d);wireGeometry(d);refreshDropTargets();
            return d.fx+" "+d.fy+" "+w+" "+h;
        } catch(RuntimeException e){destroy(d);throw e;}
    }
    private static final class DialogModality {
        static final java.awt.Dialog.ModalityType MODELESS=java.awt.Dialog.ModalityType.MODELESS;
        static final java.awt.Dialog.ModalityType MODAL=java.awt.Dialog.ModalityType.APPLICATION_MODAL;
    }
    private static JRootPane root(Dialog d){return d.window==null?d.root:d.window.getRootPane();}
    private static void defaultButton(Dialog d){Control c=d.controls.get(d.def);root(d).setDefaultButton(c!=null&&c.main instanceof JButton b?b:null);for(Control ctl:d.controls.values())if(ctl.buttonIcons!=null)buttonImages(ctl);}
    private static Icon padded(Icon icon,Insets margin){
        if(icon==null)return null;
        return new Icon(){
            public int getIconWidth(){return Math.max(0,icon.getIconWidth()+margin.left+margin.right);}
            public int getIconHeight(){return Math.max(0,icon.getIconHeight()+margin.top+margin.bottom);}
            public void paintIcon(Component c,Graphics g,int x,int y){icon.paintIcon(c,g,x+margin.left,y+margin.top);}
        };
    }
    private static void buttonImages(Control c){
        JButton b=(JButton)c.main;
        Icon normal=c.buttonIcons.exact(0,"NORMAL");
        java.util.function.IntFunction<Icon> state=i->{Icon icon=c.buttonIcons.exact(i,"NORMAL");return padded(icon==null?normal:icon,c.ilMargin);};
        b.setIcon(state.apply(b.isDefaultButton()||b.isFocusOwner()?4:0));b.setRolloverIcon(state.apply(1));b.setPressedIcon(state.apply(2));b.setDisabledIcon(state.apply(3));b.setRolloverEnabled(true);
        b.setHorizontalTextPosition(c.ilAlign.equals("RIGHT")?SwingConstants.LEFT:c.ilAlign.equals("LEFT")?SwingConstants.RIGHT:SwingConstants.CENTER);
        b.setVerticalTextPosition(c.ilAlign.equals("BOTTOM")?SwingConstants.TOP:c.ilAlign.equals("TOP")||c.ilAlign.equals("CENTER")?SwingConstants.BOTTOM:SwingConstants.CENTER);
        b.setIconTextGap(0);
    }
    private static String label(String v){return v.replace("&&","\u0000").replace("&","").replace("\u0000","&");}
    /* (dev22, Claude (Fable 5.2)) A bar may be created with its style where the rectangle would be:
       createToolBar(10, "FLAT").  The bar docks, so it needs no rectangle; the words are its style.
       Until dev22 the word was read as a number and create failed (NumberFormatException). */
    private static Map<String,String> barRecord(Map<String,String> r) {
        String kind=get(r,"kind").toUpperCase(Locale.ROOT);
        if(!(kind.equals("TOOLBAR")||kind.equals("STATUSBAR")||kind.equals("REBAR")))return r;
        StringBuilder words=new StringBuilder(get(r,"opts"));boolean any=false;
        for(String k:new String[]{"x","y","cx","cy"}){String v=get(r,k).trim();if(!v.isEmpty()&&!v.matches("[-+]?\\d+")){words.append(' ').append(v);any=true;}}
        if(!any)return r;
        Map<String,String> n=new HashMap<>(r);n.put("opts",words.toString().trim());
        for(String k:new String[]{"x","y","cx","cy"})if(!get(r,k).trim().matches("[-+]?\\d+"))n.put(k,"");
        return n;
    }
    private void add(Dialog d,Map<String,String> r0) {
        Map<String,String> r=barRecord(r0);
        Control c=new Control(get(r,"id"),get(r,"kind").toUpperCase(Locale.ROOT),get(r,"opts"),get(r,"text"));
        if(has(c.opts,"GROUP"))d.group=new ButtonGroup();
        switch(c.kind) {
            case "BUTTON" -> {JButton b=new Gdi.BitmapButton(label(c.text));b.setMargin(new Insets(0,0,0,0));c.main=b;}   // dev29: no margin of Swing's own, so a short button shows its label
            case "CHECK" -> c.main=has(c.opts,"3STATE")?new StandardControls.TriCheck(label(c.text)):new JCheckBox(label(c.text));
            case "RADIO" -> {JRadioButton b=new JRadioButton(label(c.text)); d.group.add(b);c.main=b;}
            case "STATIC","IMAGE" -> {JLabel l=new StaticText(label(c.text),c.opts);c.main=l;
                // dev25: SS_NOTIFY: a click is STN_CLICKED (0), a double click STN_DBLCLK (1), as the page sends them
                if(c.kind.equals("STATIC")&&has(c.opts,"NOTIFY"))l.addMouseListener(new MouseAdapter(){@Override public void mouseClicked(MouseEvent e){
                    if(e.getButton()==MouseEvent.BUTTON1&&l.isEnabled()&&dialogs.containsKey(d.key))fire(d.key,"CMD",c.id,e.getClickCount()==2?"1":"0","");}});}
            case "GROUP" -> {JPanel p=new JPanel();p.setOpaque(false);p.setBorder(BorderFactory.createTitledBorder(label(c.text)));c.main=p;}
            case "FRAME" -> {JPanel p=new JPanel();p.setOpaque(false);p.setBorder(BorderFactory.createLineBorder(Color.GRAY));c.main=p;}
            case "EDIT" -> {JTextComponent t=has(c.opts,"MULTILINE")?new JTextArea(c.text):new StandardControls.EditField(c.text,has(c.opts,"PASSWORD"));
                t.setEditable(!has(c.opts,"READONLY"));c.main=t;c.textLimit=new StandardControls.Limit(()->c.mute);((AbstractDocument)t.getDocument()).setDocumentFilter(c.textLimit);if(t instanceof JTextArea area){c.view=new JScrollPane(t);if(!has(c.opts,"AUTOSCROLLH")&&!has(c.opts,"HSCROLL")){area.setLineWrap(true);area.setWrapStyleWord(true);}}   // dev29: wraps as Windows' does
                t.getDocument().addDocumentListener(new DocumentListener(){public void insertUpdate(DocumentEvent e){change();}public void removeUpdate(DocumentEvent e){change();}public void changedUpdate(DocumentEvent e){change();}private void change(){if(!c.mute){c.modified=true;cmd(d,c,0x400,false);cmd(d,c,0x300,false);}}});}
            case "LIST" -> {
                boolean extended=has(c.opts,"EXTSEL")||has(c.opts,"EXTENDEDSEL");                          // dev34: EXTSEL is the word that comes
                JList<String> l=has(c.opts,"MULTI")&&!extended?new ToggleList(new DefaultListModel<>()):new JList<>(new DefaultListModel<>());
                l.setSelectionMode(has(c.opts,"MULTI")||has(c.opts,"MULTIPLESEL")||extended?ListSelectionModel.MULTIPLE_INTERVAL_SELECTION:ListSelectionModel.SINGLE_SELECTION);
                c.main=l;c.view=new JScrollPane(l);
                l.setCellRenderer(new DefaultListCellRenderer(){public Component getListCellRendererComponent(JList<?> list,Object value,int index,boolean sel,boolean focus){super.getListCellRendererComponent(list,value,index,sel,focus);putClientProperty("html.disable",true);setText(StandardControls.tabbed(Objects.toString(value,""),c.tabStops,list.getFontMetrics(list.getFont())));return this;}});
                l.addListSelectionListener(e->{if(!e.getValueIsAdjusting())cmd(d,c,1,false);});
                l.addMouseListener(new MouseAdapter(){public void mouseClicked(MouseEvent e){
                    int i=l.locationToIndex(e.getPoint());Rectangle r=i<0?null:l.getCellBounds(i,i);
                    if(SwingUtilities.isLeftMouseButton(e)&&e.getClickCount()==2&&r!=null&&r.contains(e.getPoint()))cmd(d,c,2,false);
                }});
                l.addFocusListener(new FocusAdapter(){public void focusGained(FocusEvent e){cmd(d,c,4,false);}public void focusLost(FocusEvent e){cmd(d,c,5,false);}});
            }
            case "COMBO" -> {
                JComboBox<String> b=new JComboBox<>();
                b.setEditable(!(has(c.opts,"LIST")||has(c.opts,"DROPDOWNLIST"))||has(c.opts,"SIMPLE"));
                c.main=b;
                b.setRenderer(new DefaultListCellRenderer(){public Component getListCellRendererComponent(JList<?> list,Object value,int index,boolean sel,boolean focus){super.getListCellRendererComponent(list,value,index,sel,focus);putClientProperty("html.disable",true);setText(StandardControls.tabbed(Objects.toString(value,""),c.tabStops,list.getFontMetrics(b.getFont())));return this;}});
                b.addActionListener(e->{cmd(d,c,9,false);cmd(d,c,1,false);});
                b.addFocusListener(new FocusAdapter(){public void focusGained(FocusEvent e){cmd(d,c,3,false);}public void focusLost(FocusEvent e){cmd(d,c,4,false);}});
            }
            case "LISTVIEW","TREEVIEW","TAB" -> {
                c.advanced=Views.create(c.kind,c.opts,(code,extra)->{if(dialogs.containsKey(d.key)){if(code.equals("CD"))fire(d.key,"CD",c.id,"ROWS",extra);else if(d.subs.contains(c.id+"."+code))fire(d.key,"NOTIFY",c.id,code,extra);}},this::decodeImage);
                c.main=c.advanced.main();c.view=c.advanced.component();
            }
            case "TOOLBAR","STATUSBAR","UPDOWN","MONTHCALENDAR","DATETIMEPICKER","REBAR" -> {
                Views.Notice notice=(code,extra)->{if(dialogs.containsKey(d.key)&&(code.equals("TBCUSTOMIZE")||d.subs.contains(c.id+"."+code)))fire(d.key,"NOTIFY",c.id,code,extra);};
                int auto=has(c.opts,"AUTOBUDDY")&&!d.all.isEmpty()?num(d.all.get(d.all.size()-1).id):0;
                c.advanced=switch(c.kind){
                    case "REBAR"->new Rebar(d.panel,id->{Control child=d.controls.get(id);return child==null?null:child.view;},notice,c.opts);
                    case "TOOLBAR"->new CommonControls.Toolbar(c.opts,command->{if(dialogs.containsKey(d.key))fire(d.key,"CMD",s(command),"0","");},this::decodeImage,notice);
                    case "STATUSBAR"->new CommonControls.Status(this::decodeImage,notice);
                    case "UPDOWN"->new CommonControls.UpDown(c.opts,auto,notice,(id,value)->{Control buddy=d.controls.get(s(id));if(buddy!=null&&buddy.kind.equals("EDIT"))setText(d,buddy,s(value));});
                    case "MONTHCALENDAR"->new CommonControls.Month(c.opts,notice);
                    default->new CommonControls.DateTime(c.opts,notice);
                };
                c.main=c.advanced.main();c.view=c.advanced.component();
            }
            case "PROGRESS" -> c.main=new JProgressBar(0,100);
            case "TRACKBAR" -> {
                JSlider slider=new Trackbar(has(c.opts,"VERTICAL")?SwingConstants.VERTICAL:SwingConstants.HORIZONTAL,c.opts);
                c.main=slider;
                slider.addChangeListener(e->{
                    boolean adjusting=slider.getValueIsAdjusting();
                    if(!c.mute&&(adjusting||c.adjusting))track(d,c,slider.getValue(),adjusting?"DRAG":"ENDTRACK");
                    else if(!c.mute)track(d,c,slider.getValue(),"ENDTRACK");
                    c.adjusting=adjusting;
                });
            }
            case "SCROLLBAR" -> {
                JScrollBar bar=new JScrollBar(has(c.opts,"VERTICAL")?SwingConstants.VERTICAL:SwingConstants.HORIZONTAL,0,0,0,100);
                c.main=bar;bar.addAdjustmentListener(e->scrollEvent(d,c,bar,e));
                /* dev23: the keys, as Windows' scroll bar control (Wine, dlls/win32u/scroll.c handle_kbd_event): every
                   key sends its code and then SB_ENDSCROLL without looking at the position, so also at the range's
                   ends; Home is SB_TOP (6), End SB_BOTTOM (7).  The program owns the position. */
                bar.setFocusable(true);                   // the keys themselves: routeKey
            }
            default -> throw unsupported("control "+c.kind);
        }
        if(c.view==null)c.view=c.main;
        c.main.setFont(d.font);c.view.setFont(d.font);if(has(c.opts,"NOTAB"))c.main.setFocusable(false);c.main.setEnabled(!has(c.opts,"DISABLED"));c.view.setVisible(!has(c.opts,"HIDDEN"));
        if(c.main instanceof AbstractButton b){if((c.kind.equals("CHECK")||c.kind.equals("RADIO"))&&has(c.opts,"LTEXT"))b.setHorizontalTextPosition(SwingConstants.LEFT);b.addMouseListener(new MouseAdapter(){public void mouseEntered(MouseEvent e){SwingRenderer.this.notify(d,c,"HOTITEM","1");}public void mouseExited(MouseEvent e){SwingRenderer.this.notify(d,c,"HOTITEM","0");}});b.addActionListener(e->{if(has(c.opts,"3STATE")){setCheckState(c,b,(c.state+1)%3);}cmd(d,c,0,true);});if(has(c.opts,"DEFAULT"))d.def=c.id;}
        c.main.addFocusListener(new FocusAdapter(){public void focusGained(FocusEvent e){if(c.main instanceof AbstractButton)cmd(d,c,6,false);else if(c.kind.equals("EDIT"))cmd(d,c,0x100,false);}public void focusLost(FocusEvent e){if(c.main instanceof AbstractButton)cmd(d,c,7,false);else if(c.kind.equals("EDIT")){if(c.textLimit!=null)c.textLimit.typing=false;cmd(d,c,0x200,false);}}});
        /* dev25: the notifications every control has (connectNotifyEvent), sent only when connected, as the page:
           NM_CLICK, NM_DBLCLK (after its two clicks), NM_RCLICK, NM_SETFOCUS, NM_KILLFOCUS, NM_RETURN.
           A date-time picker sends its own focus notices. */
        {
            Component inner=c.main instanceof JScrollPane sp&&sp.getViewport().getView()!=null?sp.getViewport().getView():c.main;
            MouseAdapter nm=new MouseAdapter(){@Override public void mouseClicked(MouseEvent e){
                if(e.getButton()==MouseEvent.BUTTON1){SwingRenderer.this.notify(d,c,"NM_CLICK","");if(e.getClickCount()==2)SwingRenderer.this.notify(d,c,"NM_DBLCLK","");}
                else if(e.getButton()==MouseEvent.BUTTON3)SwingRenderer.this.notify(d,c,"NM_RCLICK","");}};
            inner.addMouseListener(nm);if(inner!=c.main)c.main.addMouseListener(nm);
            FocusAdapter nf=new FocusAdapter(){
                boolean within(FocusEvent e){Component o=e.getOppositeComponent();return o!=null&&(o==c.view||SwingUtilities.isDescendingFrom(o,c.view));}
                @Override public void focusGained(FocusEvent e){if(!within(e)&&!c.kind.equals("DATETIMEPICKER"))SwingRenderer.this.notify(d,c,"NM_SETFOCUS","");}
                @Override public void focusLost(FocusEvent e){if(!within(e)&&!c.kind.equals("DATETIMEPICKER"))SwingRenderer.this.notify(d,c,"NM_KILLFOCUS","");}};
            inner.addFocusListener(nf);
            inner.addKeyListener(new KeyAdapter(){@Override public void keyPressed(KeyEvent e){if(e.getKeyCode()==KeyEvent.VK_ENTER)SwingRenderer.this.notify(d,c,"NM_RETURN","");}});
        }
        c.view.setBounds(round(num(get(r,"x"))*d.fx),round(num(get(r,"y"))*d.fy),Math.max(1,round(num(get(r,"cx"))*d.fx)),Math.max(1,round((c.kind.equals("COMBO")&&!has(c.opts,"SIMPLE")?12:num(get(r,"cy")))*d.fy)));
        d.panel.add(c.view);if(has(c.opts,"OWNER"))d.panel.setComponentZOrder(c.view,0);d.all.add(c);if(!c.id.equals("-1"))d.controls.put(c.id,c);
        if(c.advanced instanceof CommonControls.UpDown ud&&ud.buddy!=0&&(has(c.opts,"LEFT")||has(c.opts,"RIGHT"))){
            Control buddy=d.controls.get(s(ud.buddy));if(buddy!=null){
                Rectangle b=buddy.view.getBounds();int w=Math.max(1,round(9*d.fx));
                c.view.setBounds(has(c.opts,"RIGHT")?b.x+b.width-w-1:b.x+1,b.y+1,w,Math.max(1,b.height-2));d.panel.setComponentZOrder(c.view,0);
            }
        }
        dock(d);defaultButton(d);d.panel.revalidate();d.panel.repaint();
    }
    private void destroy(Dialog d){
        for(Dialog child:new ArrayList<>(dialogs.values()))if(child.parent==d)destroy(child);
        drops.destroy(d.key);drops.uninstall(d.panel);toolTips.destroy(d.key);for(Control c:d.all)if(c.advanced!=null)c.advanced.dispose();
        if(d.endTimer!=null)d.endTimer.stop();
        if(capture!=null&&capture.dialog==d)capture=null;
        if(active==d){active=null;keysDown.clear();}
        for(String k:new ArrayList<>(hoverTimers.keySet()))if(k.startsWith(d.key+" ")){hoverTimers.remove(k).stop();}
        lastMove.keySet().removeIf(k->k.startsWith(d.key+" "));
        dialogs.remove(d.key);events.removeIf(e->e.startsWith(d.key+FS));d.visible=false;
        if(d.window!=null)d.window.dispose();else if(d.parent!=null)d.parent.panel.remove(d.root);
        refreshDropTargets();
    }
    private String show(Dialog d,String how){
        d.visible=!has(how,"HIDE");
        if(!d.visible&&capture!=null&&capture.dialog==d)capture=null;
        if(!d.visible&&toolTips.current!=null&&toolTips.current.dialog().equals(d.key))toolTips.clear(true);
        if(d.window!=null){if(!d.visible)d.window.setVisible(false);else SwingUtilities.invokeLater(()->{if(d.visible&&dialogs.containsKey(d.key))d.window.setVisible(true);});}
        else if(d.parent!=null){d.root.setVisible(d.visible);if(d.visible)d.parent.panel.setComponentZOrder(d.root,0);}
        return "1";
    }
    private String dispatch(String name,String[] a){
        String key=at(a,0),id=at(a,1);
        switch(name){
            case "create":return create(a);
            case "clipboard":return clipboard(at(a,0),at(a,1));
            case "dropPath":return drops.path(key,num(id));
            case "dropName":return drops.name(key,num(id));
            case "dropSize":return drops.size(key,num(id));
            case "dropFile":return drops.piece(key,num(id),Long.parseLong(at(a,2)),Integer.parseInt(at(a,3)));
            case "dropFree":return drops.free(key);
            case "measure": {FontMetrics f=metrics(font(id,at(a,2)));int w=f.stringWidth(key),h=f.getHeight();return (int)Math.ceil(w/fx(f))+" "+(int)Math.ceil(h/fy(f))+" "+w+" "+h+" "+fx(f)+" "+fy(f);}
            case "screen": {Dimension z=headless?new Dimension(1024,768):Toolkit.getDefaultToolkit().getScreenSize();return z.width+" "+z.height;}
            case "soundLoad":return sounds.load(key,id);      // dev32
            case "soundPlay":return sounds.play(key,level(id,1),level(at(a,2),0),at(a,3).equals("1"));
            case "soundStop":return sounds.stop(key);
            case "soundCount":return sounds.count(key);
            case "image":images.put(key,id);decodedImages.remove(key);return "1";
            case "gdiShow":return s(publishGdi());
            case "keyDown":return yes(keysDown.contains(num(key)));
            case "windowAt":return windowAt(num(key),num(id));
            case "gdiBatch":return batch(key);
            case "hasImage":return yes(images.containsKey(key));
            case "topDialog": {if(active!=null&&active.visible)return active.key;String last="";for(Dialog d:dialogs.values())if(d.visible&&d.parent==null)last=d.key;return last;}
            case "msgBox":return box(a);
            case "deliver":return delivery.deliver(key,id,at(a,2),at(a,3));
            case "popupMenu":return popup(a);
        }
        Dialog d=dialogs.get(key);
        if(d==null)return name.equals("op")?"":"0";
        Control c=d.controls.get(id);
        return switch(name){
            case "addControl" -> {add(d,record(id));yield "1";}
            case "show" -> show(d,id);
            case "destroy" -> {destroy(d);yield "1";}
            case "sub" -> {d.subs.add(id+"."+at(a,2));if(id.equals("0")&&at(a,2).equals("DROPFILES"))refreshDropTargets();yield "1";}
            case "setMenu" -> {
                JMenuBar bar=Menus.bar(id,selected->{if(dialogs.containsKey(d.key))fire(d.key,"CMD",selected,"0","");});
                root(d).setJMenuBar(bar.getMenuCount()==0&&bar.getComponentCount()==0?null:bar);
                if(d.window!=null)d.window.pack();
                yield "1";
            }
            case "op" -> at(a,2).startsWith("tip.")?toolTips.op(d.key,id,at(a,2).substring(4),at(a,3),at(a,4)):id.equals("0")||c!=null?op(d,c,at(a,2),at(a,3),at(a,4),at(a,5)):at(a,2).equals("exists")?"0":"";
            case "msg" -> c==null?"0":msg(d,c,num(at(a,2)),num(at(a,3)),num(at(a,4)));
            default -> throw unsupported("call "+name);
        };
    }
    private void wm(Dialog d,String code,String extra){
        if(dialogs.containsKey(d.key)&&d.subs.contains("0."+code))fire(d.key,"WM","0",code,extra);
    }
    private void scrollEvent(Dialog d,Control c,JScrollBar bar,AdjustmentEvent e){
        if(c.mute||!dialogs.containsKey(d.key))return;
        int value=e.getValue();
        if(e.getValueIsAdjusting()){
            if(value!=c.scrollLast){c.scrollDragged=true;fire(d.key,"SB",c.id,"5",s(value));}
            c.adjusting=true;c.scrollLast=value;return;
        }
        if(c.adjusting){
            c.adjusting=false;if(c.scrollDragged)fire(d.key,"SB",c.id,"4",s(value));c.scrollDragged=false;
        }else if(value!=c.scrollPosition){
            int code=switch(e.getAdjustmentType()){
                case AdjustmentEvent.UNIT_DECREMENT->0;case AdjustmentEvent.UNIT_INCREMENT->1;
                case AdjustmentEvent.BLOCK_DECREMENT->2;case AdjustmentEvent.BLOCK_INCREMENT->3;
                default->value==bar.getMinimum()?6:value==bar.getMaximum()?7:value<c.scrollPosition?0:1;
            };fire(d.key,"SB",c.id,s(code),"0");
        }else return;
        c.mute=true;try{bar.setValue(c.scrollPosition);}finally{c.mute=false;}c.scrollLast=c.scrollPosition;
        fire(d.key,"SB",c.id,"8","0");
    }
    private String scrollOp(Control c,JScrollBar bar,String name,String a,String b){
        c.mute=true;try{return switch(name){
            case "sb.getRange"->bar.getMinimum()+" "+bar.getMaximum();
            case "sb.getPos"->s(c.scrollPosition);
            case "sb.range"->{int lo=num(a),hi=num(b);if(lo>hi)throw new IllegalArgumentException("scroll range");c.scrollPosition=Math.max(lo,Math.min(hi,c.scrollPosition));bar.setValues(c.scrollPosition,0,lo,hi);c.scrollLast=bar.getValue();yield "1";}
            case "sb.pos"->{c.scrollPosition=Math.max(bar.getMinimum(),Math.min(bar.getMaximum(),num(a)));if(!c.adjusting){bar.setValue(c.scrollPosition);c.scrollLast=c.scrollPosition;}yield "1";}
            default->throw unsupported("scrollbar "+name);
        };}finally{c.mute=false;}
    }
    private void notify(Dialog d,Control c,String code,String extra){if(dialogs.containsKey(d.key)&&d.subs.contains(c.id+"."+code))fire(d.key,"NOTIFY",c.id,code,extra);}
    private static int trackPage(Control c,JSlider s){return c.pageSet?c.page:Math.max(1,Math.round((s.getMaximum()-s.getMinimum())/5f));}
    private boolean trackKey(Dialog d,Control c,KeyEvent e,int vk){
        if(!(c.main instanceof JSlider slider))return false;
        if(e.getID()==KeyEvent.KEY_RELEASED&&c.trackKey){c.trackKey=false;track(d,c,slider.getValue(),"ENDTRACK");return true;}
        if(e.getID()!=KeyEvent.KEY_PRESSED)return false;String code;int value=slider.getValue();
        switch(vk){case 37,38:code="UP";value-=c.line;break;case 39,40:code="DOWN";value+=c.line;break;case 33:code="PAGEUP";value-=trackPage(c,slider);break;case 34:code="PAGEDOWN";value+=trackPage(c,slider);break;case 36:code="TOP";value=slider.getMinimum();break;case 35:code="BOTTOM";value=slider.getMaximum();break;default:return false;}
        c.mute=true;try{slider.setValue(value);}finally{c.mute=false;}c.trackKey=true;track(d,c,slider.getValue(),code);return true;
    }
    private void track(Dialog d,Control c,int value,String phase){
        if(dialogs.containsKey(d.key)&&d.subs.contains(c.id+".TRACK"))fire(d.key,"NOTIFY",c.id,"TRACK",s(value)+FS+phase);
    }
    private Point screenOrigin(Component c){
        if(c.isShowing())return c.getLocationOnScreen();
        Point p=new Point();for(Component k=c;k!=null;k=k.getParent()){p.translate(k.getX(),k.getY());}return p;
    }
    private Component outer(Dialog d){return d.window!=null?d.window:d.parent!=null?d.root:d.panel;}
    private void wireGeometry(Dialog d){
        d.lastSize=d.panel.getSize();d.lastPosition=outer(d).getLocation();
        d.endTimer=new javax.swing.Timer(250,e->{
            wm(d,"SIZEMOVEENDED","");
            if(dialogs.containsKey(d.key)&&d.resizeRules!=null&&d.resizeRules.ended)fire(d.key,"WM","0","RASIZEENDED","");
        });d.endTimer.setRepeats(false);
        ComponentAdapter listener=new ComponentAdapter(){
            @Override public void componentResized(ComponentEvent e){geometry(d,true);}
            @Override public void componentMoved(ComponentEvent e){geometry(d,true);}
        };
        d.panel.addComponentListener(listener);
        if(outer(d)!=d.panel)outer(d).addComponentListener(listener);
    }
    private void geometry(Dialog d,boolean nativeEvent){
        if(!dialogs.containsKey(d.key)||d.lastSize==null||d.programmaticGeometry)return;
        Dimension size=d.panel.getSize();Point pos=outer(d).getLocation();
        boolean resized=!size.equals(d.lastSize),moved=!pos.equals(d.lastPosition);
        if(!resized&&!moved)return;
        d.lastSize=size;d.lastPosition=pos;
        if(resized){
            // The native window border need not send an AWT mouse event.
            // A native size change not already handled by resize() is the
            // sizing proposal; our reply is applied without another proposal.
            if(nativeEvent&&d.window!=null&&d.visible)wm(d,"RESIZING",rect(outer(d),false)+FS+"BOTTOMRIGHT");
            if(nativeEvent&&d.window!=null&&d.resizeRules!=null){
                Dimension clamped=d.resizeRules.clamp(size.width,size.height);
                if(!clamped.equals(size)){
                    int dx=Math.max(0,d.window.getWidth()-size.width),dy=Math.max(0,d.window.getHeight()-size.height);
                    d.programmaticGeometry=true;
                    try{d.window.setSize(clamped.width+dx,clamped.height+dy);d.window.validate();}
                    finally{d.programmaticGeometry=false;}
                    size=d.panel.getSize();d.lastSize=size;
                }
            }
            if(d.resizeRules!=null)d.resizeRules.layout(d.panel);
            dock(d);layoutPages(d);
            wm(d,"RESIZE",size.width+FS+size.height);
        }
        if(moved)wm(d,"MOVE",pos.x+FS+pos.y);
        wm(d,"POSCHANGED","");
        d.endTimer.restart();
    }
    private void dock(Dialog d){
        for(Control c:d.all){
            if(c.view.getParent()!=d.panel)continue;
            if(c.advanced instanceof Rebar||c.advanced instanceof CommonControls.Toolbar){
                if(!has(c.opts,"CCS_NOPARENTALIGN")&&!has(c.opts,"CCS_NORESIZE")){int h=Math.max(24,c.view.getPreferredSize().height);c.view.setBounds(0,has(c.opts,"CCS_BOTTOM")?Math.max(0,d.panel.getHeight()-h):0,d.panel.getWidth(),h);}
            }else if(c.advanced instanceof CommonControls.Status st){
                int h=st.getPreferredSize().height;c.view.setBounds(0,Math.max(0,d.panel.getHeight()-h),d.panel.getWidth(),h);
            }else continue;
            d.panel.setComponentZOrder(c.view,0);c.view.doLayout();
        }
    }
    private void applyLimits(Dialog d){
        if(d.window!=null){
            Dimension current=d.window.getSize(),client=d.panel.getSize();
            int dx=Math.max(0,current.width-client.width),dy=Math.max(0,current.height-client.height);
            Dimension min=d.resizeRules.min,max=d.resizeRules.max;
            d.window.setMinimumSize(new Dimension(min.width+dx,min.height+dy));
            d.window.setMaximumSize(new Dimension((int)Math.min(Integer.MAX_VALUE,(long)max.width+dx),(int)Math.min(Integer.MAX_VALUE,(long)max.height+dy)));
        }
    }
    private void resize(Dialog d,int w,int h,boolean clientSize){
        if(d.window!=null){
            int dx=Math.max(0,d.window.getWidth()-d.panel.getWidth()),dy=Math.max(0,d.window.getHeight()-d.panel.getHeight());
            Dimension wanted=new Dimension(Math.max(1,w-(clientSize?0:dx)),Math.max(1,h-(clientSize?0:dy)));
            if(d.resizeRules!=null)wanted=d.resizeRules.clamp(wanted.width,wanted.height);
            d.window.setSize(wanted.width+dx,wanted.height+dy);d.window.validate();
        }else{
            Dimension wanted=d.resizeRules==null?new Dimension(Math.max(1,w),Math.max(1,h)):d.resizeRules.clamp(w,h);
            if(d.parent!=null){d.root.setSize(wanted);d.root.doLayout();d.root.getLayeredPane().doLayout();}
            d.panel.setSize(wanted);
        }
        geometry(d,false);
    }
    private void layoutPages(Dialog d){
        for(var entry:d.pages.entrySet()){
            Control c=d.controls.get(entry.getKey());if(c==null||!(c.main instanceof JTabbedPane tabs))continue;
            tabs.doLayout();Component tab=tabs.getSelectedComponent();if(tab==null)continue;
            Rectangle r=SwingUtilities.convertRectangle(tabs,tab.getBounds(),d.panel);
            for(String key:entry.getValue()){
                Dialog child=dialogs.get(key);if(child==null)continue;
                d.panel.setComponentZOrder(child.root,0);child.root.setBounds(r.x+2,r.y+2,Math.max(1,r.width-4),Math.max(1,r.height-4));child.root.doLayout();
                child.panel.setSize(Math.max(1,r.width-4),Math.max(1,r.height-4));geometry(child,false);
            }
        }
    }
    private Target target(Component component){
        if(component==null)return null;
        for(Component p=component;p!=null;p=p.getParent()){
            for(Dialog d:dialogs.values()){
                if(p==d.panel)return new Target(d,null);
                for(Control c:d.all)if(c.view==p&&!c.id.equals("-1"))return new Target(d,c);
                if(p==d.window)return new Target(d,null);
            }
        }
        return null;
    }
    private void refreshDropTargets(){
        if(headless)return;boolean needed=dialogs.values().stream().anyMatch(d->d.subs.contains("0.DROPFILES"));
        for(Dialog d:dialogs.values())if(needed)drops.install(d.panel);else drops.uninstall(d.panel);
    }
    private Target dropTarget(Component host,Point location){
        if(closed||host==null)return null;
        Component hit=host;
        if(host instanceof Container container){Component deepest=SwingUtilities.getDeepestComponentAt(container,location.x,location.y);if(deepest!=null)hit=deepest;}
        for(Component p=hit;p!=null;p=p.getParent()){
            for(Dialog d:dialogs.values()){
                if(p!=d.panel||!d.visible||!d.enabled||!d.subs.contains("0.DROPFILES"))continue;
                for(Component q=hit;q!=d.panel&&q!=null;q=q.getParent())
                    for(Control c:d.all)if(c.view==q&&!c.id.equals("-1"))return new Target(d,c);
                return new Target(d,null);
            }
        }
        return null;
    }
    // The native AWT adapter and the deterministic headless witness share this path.
    boolean receiveDrop(Component host,Point point,Transferable data){
        Target t=dropTarget(host,point);if(t==null)return false;
        List<Path> paths=FileDrops.paths(data);if(paths.isEmpty())return false;
        Point p=SwingUtilities.convertPoint(host,point,t.dialog.panel);
        String token=drops.retain(t.dialog.key,paths);
        fire(t.dialog.key,"DROP",t.id(),token,p.x+" "+p.y+" "+paths.size());return true;
    }
    private String focusId(Dialog d){
        Target t=target(KeyboardFocusManager.getCurrentKeyboardFocusManager().getFocusOwner());return t!=null&&t.dialog==d?t.id():"0";
    }
    private void activate(Dialog d,String how){
        if(!dialogs.containsKey(d.key))return;
        while(d.parent!=null)d=d.parent;
        if(active==d)return;
        Dialog old=active;active=d;
        if(old!=null)wm(old,"ACTIVATE","INACTIVE"+FS+d.key+FS+focusId(old));
        wm(d,"ACTIVATE",how+FS+(old==null?"0":old.key)+FS+focusId(d));
    }
    static int virtualKey(int k){
        if(k>=KeyEvent.VK_F13&&k<=KeyEvent.VK_F24)return 124+k-KeyEvent.VK_F13;
        return switch(k){
            case KeyEvent.VK_ENTER->13;case KeyEvent.VK_DELETE->46;case KeyEvent.VK_INSERT->45;
            case KeyEvent.VK_PRINTSCREEN->44;case KeyEvent.VK_META,KeyEvent.VK_WINDOWS->91;
            case KeyEvent.VK_CONTEXT_MENU->93;case KeyEvent.VK_NUM_LOCK->144;case KeyEvent.VK_SCROLL_LOCK->145;
            case KeyEvent.VK_SEMICOLON->186;case KeyEvent.VK_EQUALS->187;case KeyEvent.VK_COMMA->188;
            case KeyEvent.VK_MINUS->189;case KeyEvent.VK_PERIOD->190;case KeyEvent.VK_SLASH->191;
            case KeyEvent.VK_BACK_QUOTE->192;case KeyEvent.VK_OPEN_BRACKET->219;case KeyEvent.VK_BACK_SLASH->220;
            case KeyEvent.VK_CLOSE_BRACKET->221;case KeyEvent.VK_QUOTE->222;
            default->k>=1&&k<=255?k:0;
        };
    }
    boolean routeKey(KeyEvent e){
        if(closed)return false;Target t=target(e.getComponent());if(t==null)return false;
        if(e.getComponent() instanceof JComponent field&&field.getClientProperty("oodialog.labelEditor") instanceof ViewInteraction.Editor editor){if(e.getID()==KeyEvent.KEY_PRESSED&&(e.getKeyCode()==KeyEvent.VK_ENTER||e.getKeyCode()==KeyEvent.VK_ESCAPE)){editor.end(e.getKeyCode()==KeyEvent.VK_ENTER,false);return true;}return false;}
        Dialog d=t.dialog;int vk=virtualKey(e.getKeyCode());
        if(e.getID()==KeyEvent.KEY_RELEASED){keysDown.remove(vk);if(!e.isShiftDown())keysDown.remove(16);if(!e.isControlDown())keysDown.remove(17);if(!e.isAltDown())keysDown.remove(18);return t.control!=null&&trackKey(d,t.control,e,vk);}
        if(e.getID()!=KeyEvent.KEY_PRESSED||vk==0)return false;
        keysDown.add(vk);if(e.isShiftDown())keysDown.add(16);if(e.isControlDown())keysDown.add(17);if(e.isAltDown())keysDown.add(18);
        if(d.subs.contains("0.KEY"))fire(d.key,"KEY",s(vk),(e.isShiftDown()?"S":"")+(e.isControlDown()?"C":"")+(e.isAltDown()?"A":""),t.id());
        if(t.control!=null&&trackKey(d,t.control,e,vk))return true;
        if(t.control!=null&&t.control.kind.equals("SCROLLBAR")&&e.getModifiersEx()==0){   // dev23: see the SCROLLBAR control's note
            int code=switch(vk){case 37,38->0;case 39,40->1;case 33->2;case 34->3;case 36->6;case 35->7;default->-1;};
            if(code>=0){fire(d.key,"SB",t.control.id,s(code),"0");fire(d.key,"SB",t.control.id,"8","0");return true;}
        }
        if(t.control!=null&&t.control.main instanceof JList<?> list&&has(t.control.opts,"KEYINPUT"))notify(d,t.control,"VKEYTOITEM",s(vk)+FS+Math.max(0,list.getSelectedIndex()));
        if(t.control!=null&&t.control.grandChild&&(vk==13||vk==27||vk==9)){if(vk!=9||t.control.gcTab)fire(d.key,"GC",t.id(),vk==13?"enter":vk==27?"escape":"tab","");return true;}
        if(t.control!=null&&t.control.advanced instanceof CommonControls.DateTime dt&&dt.key(e,vk))return true;
        if(vk==27){Dialog owner=d;while(owner.parent!=null&&!owner.controls.containsKey("2"))owner=owner.parent;if(owner.closeBox)fire(owner.key,"CMD","2","0","");return true;}
        if(vk==112){if(d.subs.contains("0.HELP"))wm(d,"HELP",t.id()+FS+pointer.x+FS+pointer.y);else fire(d.key,"CMD","9","0","");return true;}
        if(vk==13&&t.control!=null&&t.control.advanced instanceof CommonControls.Control){
            if(e.getComponent() instanceof AbstractButton nested){if(nested.isEnabled())nested.doClick(0);return true;}
            if(t.control.advanced instanceof CommonControls.DateTime&&e.getComponent() instanceof JFormattedTextField)return false;
        }
        if(vk==13&&t.control!=null&&t.control.advanced instanceof Views.ListView)return false;
        if(vk==13&&!e.isAltDown()&&!e.isControlDown()&&!(e.getComponent() instanceof JTextArea)){
            Dialog owner=d;while(owner.parent!=null&&!owner.controls.containsKey(owner.def))owner=owner.parent;
            Control button=t.control!=null&&t.control.main instanceof JButton?t.control:owner.controls.get(owner.def);
            if(button!=null&&button.main instanceof JButton b){if(b.isEnabled())b.doClick(0);}
            else fire(owner.key,"CMD","1","0","");
            return true;
        }
        return false;
    }
    private static final Set<String> MOUSE_NAMES=Set.of("MOUSEMOVE","MOUSEWHEEL","MOUSELEAVE","MOUSEHOVER",
        "LBUTTONDOWN","LBUTTONUP","LBUTTONDBLCLK","MBUTTONDOWN","MBUTTONUP","MBUTTONDBLCLK","RBUTTONDOWN","RBUTTONUP","RBUTTONDBLCLK");
    private int buttons(MouseEvent e){int m=e.getModifiersEx();return ((m&InputEvent.BUTTON1_DOWN_MASK)!=0?1:0)|((m&InputEvent.BUTTON3_DOWN_MASK)!=0?2:0)|((m&InputEvent.BUTTON2_DOWN_MASK)!=0?4:0);}
    private String mouseState(MouseEvent e){
        List<String> parts=new ArrayList<>();if(e.isControlDown())parts.add("Control");
        int b=buttons(e);if((b&1)!=0)parts.add("lButton");if((b&4)!=0)parts.add("mButton");if((b&2)!=0)parts.add("rButton");if(e.isShiftDown())parts.add("Shift");
        return parts.isEmpty()?"None":String.join(",",parts);
    }
    private boolean mouseEvent(Target t,String name,MouseEvent e,int delta){
        Dialog d=t.dialog;if(!dialogs.containsKey(d.key)||!d.mouseSubs.contains(t.id()+"."+name))return false;
        if(name.equals("MOUSEMOVE")){
            long now=System.nanoTime(),last=lastMove.getOrDefault(t.handle(),Long.MIN_VALUE/2);
            if(now-last<30_000_000)return true;lastMove.put(t.handle(),now);
        }
        Point p=new Point(e.getXOnScreen(),e.getYOnScreen());
        if(!name.equals("MOUSEWHEEL")){Point base=screenOrigin(t.host());p.translate(-base.x,-base.y);}
        fire(d.key,"MOUSE",t.id(),name,mouseState(e)+" "+p.x+" "+p.y+" "+delta);return true;
    }
    private void hover(Target t,MouseEvent e){
        if(!t.dialog.mouseSubs.contains(t.id()+".MOUSEHOVER"))return;
        javax.swing.Timer old=hoverTimers.remove(t.handle());if(old!=null)old.stop();
        javax.swing.Timer timer=new javax.swing.Timer(400,ev->{hoverTimers.remove(t.handle());mouseEvent(t,"MOUSEHOVER",e,0);});
        timer.setRepeats(false);hoverTimers.put(t.handle(),timer);timer.start();
    }
    void routeMouse(MouseEvent e){
        if(closed)return;Target t=target(e.getComponent());
        if(t==null&&capture==null){toolTips.clear(true);return;}
        pointer=new Point(e.getXOnScreen(),e.getYOnScreen());mouseButtons=buttons(e);
        int event=e.getID();
        if(t!=null&&(event==MouseEvent.MOUSE_MOVED||event==MouseEvent.MOUSE_DRAGGED||event==MouseEvent.MOUSE_ENTERED)){
            Point base=screenOrigin(t.host());String item=null;
            if(t.control!=null&&t.dialog.subs.contains(t.id()+".GETINFOTIP")){
                if(t.control.advanced instanceof Views.ListView lv&&t.control.main instanceof JList<?> list){Point p=screenOrigin(list);int row=lv.hitList(new Point(pointer.x-p.x,pointer.y-p.y));if(row>=0)item=s(row);}
                else if(t.control.main instanceof JTable table){Point p=screenOrigin(table);int row=table.rowAtPoint(new Point(pointer.x-p.x,pointer.y-p.y));if(row>=0)item=s(table.convertRowIndexToModel(row));}
                else if(t.control.main instanceof JTree tree){Point p=screenOrigin(tree);javax.swing.tree.TreePath path=tree.getPathForLocation(pointer.x-p.x,pointer.y-p.y);if(path!=null&&path.getLastPathComponent() instanceof Views.Node node)item=s(node.id);}
            }
            toolTips.move(t.dialog.key,t.id(),t.host(),new Point(pointer.x-base.x,pointer.y-base.y),pointer,item);
        }else if(event==MouseEvent.MOUSE_PRESSED||event==MouseEvent.MOUSE_EXITED&&(t==null||!new Rectangle(screenOrigin(t.host()),t.host().getSize()).contains(pointer)))toolTips.clear(true);
        String label=switch(e.getButton()){case MouseEvent.BUTTON1->"L";case MouseEvent.BUTTON2->"M";case MouseEvent.BUTTON3->"R";default->"";};
        String name=switch(event){
            case MouseEvent.MOUSE_MOVED,MouseEvent.MOUSE_DRAGGED->"MOUSEMOVE";
            case MouseEvent.MOUSE_PRESSED->label+"BUTTONDOWN";case MouseEvent.MOUSE_RELEASED->label+"BUTTONUP";
            case MouseEvent.MOUSE_CLICKED->e.getClickCount()==2?label+"BUTTONDBLCLK":"";
            case MouseEvent.MOUSE_EXITED->"MOUSELEAVE";case MouseEvent.MOUSE_WHEEL->"MOUSEWHEEL";default->"";
        };
        if(t!=null&&event==MouseEvent.MOUSE_PRESSED)activate(t.dialog,"CLICKACTIVE");
        if(t!=null&&e.isPopupTrigger()&&t.dialog.subs.contains("0.CTX")){fire(t.dialog.key,"CTX",t.id(),s(pointer.x),s(pointer.y));e.consume();}
        if(capture!=null&&event!=MouseEvent.MOUSE_WHEEL)t=capture;
        if(t==null)return;
        if(event==MouseEvent.MOUSE_ENTERED){hover(t,e);if(t.control!=null)hover(new Target(t.dialog,null),e);return;}
        if(event==MouseEvent.MOUSE_EXITED){
            Point base=screenOrigin(t.host());if(new Rectangle(base,t.host().getSize()).contains(pointer))return;
            javax.swing.Timer old=hoverTimers.remove(t.handle());if(old!=null)old.stop();
            if(t.control!=null){
                Target parent=new Target(t.dialog,null);Point po=screenOrigin(parent.host());
                if(!new Rectangle(po,parent.host().getSize()).contains(pointer)){
                    javax.swing.Timer pending=hoverTimers.remove(parent.handle());if(pending!=null)pending.stop();
                    if(capture==null)mouseEvent(parent,"MOUSELEAVE",e,0);
                }
            }
        }
        if(name.isEmpty())return;
        int delta=e instanceof MouseWheelEvent w?(w.getWheelRotation()<0?120:-120):0;
        boolean handled=mouseEvent(t,name,e,delta);
        if(capture==null&&t.control!=null&&!name.equals("MOUSELEAVE")&&(!name.equals("MOUSEWHEEL")||!handled))handled|=mouseEvent(new Target(t.dialog,null),name,e,delta);
        if(name.equals("MOUSEWHEEL")&&handled)e.consume();
    }
    private String mouseOp(Target t,String verb,String arg){
        String old=capture==null?"":capture.handle();
        switch(verb){
            case "capture":capture=t;return old;
            case "release":capture=null;return old;
            case "getCapture":return old;
            case "state":return pointer.x+" "+pointer.y+" "+mouseButtons;
            case "cursor":{
                String prev=cursorName;int type=switch(arg){
                    case "", "default", "auto"->Cursor.DEFAULT_CURSOR;case "crosshair"->Cursor.CROSSHAIR_CURSOR;case "pointer"->Cursor.HAND_CURSOR;
                    case "text"->Cursor.TEXT_CURSOR;case "progress","wait"->Cursor.WAIT_CURSOR;case "move"->Cursor.MOVE_CURSOR;
                    case "ns-resize"->Cursor.N_RESIZE_CURSOR;case "ew-resize"->Cursor.E_RESIZE_CURSOR;case "nesw-resize"->Cursor.NE_RESIZE_CURSOR;case "nwse-resize"->Cursor.NW_RESIZE_CURSOR;
                    case "help","not-allowed"->Cursor.DEFAULT_CURSOR;default->-1;
                };
                if(type<0)throw unsupported("custom cursor "+arg);
                cursorName=arg;for(Dialog d:dialogs.values())d.panel.setCursor(Cursor.getPredefinedCursor(type));return prev;
            }
            default:throw unsupported("mouse "+verb);
        }
    }
    private String windowAt(int x,int y){
        List<Dialog> order=new ArrayList<>(dialogs.values());Collections.reverse(order);
        for(Dialog d:order){
            if(!d.visible||(!headless&&!d.panel.isShowing()))continue;
            boolean visible=true;for(Dialog parent=d.parent;parent!=null;parent=parent.parent)visible&=parent.visible;
            if(!visible)continue;
            Point p=screenOrigin(d.panel);int dx=x-p.x,dy=y-p.y;
            if(!d.panel.contains(dx,dy)){
                if(d.window!=null&&d.window.getBounds().contains(x,y))return d.key+" 0";
                continue;
            }
            Component c=SwingUtilities.getDeepestComponentAt(d.panel,dx,dy);Target t=target(c);
            if(t!=null&&t.dialog.visible)return t.handle();return d.key+" 0";
        }
        return "";
    }
    Delivery.Document deliveryForTest(){return delivery.current();}
    // Package-private test witness access to real Swing components; no new Rexx API.
    JComponent componentForTest(String key,String id){Dialog d=dialogs.get(key);return id.equals("0")?d.panel:d.controls.get(id).main;}
    private BufferedImage decodeImage(String key){
        if(!images.containsKey(key))return null;
        return decodedImages.computeIfAbsent(key,k->{
            String data=images.get(k);int split=data.indexOf(',');
            if(split<0||!data.substring(0,split).contains(";base64"))throw unsupported("image encoding");
            try{
                byte[] bytes=Base64.getDecoder().decode(data.substring(split+1));
                BufferedImage img=data.startsWith("data:image/svg+xml;")?SvgImage.decode(bytes):IconImage.matches(bytes)?IconImage.decode(bytes):ImageIO.read(new ByteArrayInputStream(bytes));
                if(img==null)throw unsupported("image format");return img;
            }catch(IOException e){throw new IllegalArgumentException("invalid image",e);}
        });
    }
    private String gdi(Dialog d,Control c,String verb,String values,String style){
        Gdi.Surface surface=d.panel.surface(c==null?d.panel:c.view);
        if(verb.equals("ownerDraw")&&c!=null){
            c.ownerDraw=true;
            if(c.main instanceof AbstractButton b){b.getAccessibleContext().setAccessibleName(c.text);b.setText("");}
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
    Icon messageIcon(int kind){
        String key=switch(kind){case JOptionPane.ERROR_MESSAGE->"dialog-error";case JOptionPane.WARNING_MESSAGE->"dialog-warning";case JOptionPane.QUESTION_MESSAGE->"dialog-question";case JOptionPane.INFORMATION_MESSAGE->"dialog-information";default->"";};
        if(key.isEmpty())return null;
        try{BufferedImage image=decodeImage("kde:"+key+".svg");return image==null?null:new ImageIcon(image.getScaledInstance(32,32,Image.SCALE_SMOOTH));}
        catch(IllegalArgumentException|UnsupportedOperationException ex){return null;}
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
        /* dev25: a box whose owner is disposed is disposed with it by Swing, and then answered as if closed (Yes, for a
           Yes/No box).  Seen about 1 run in 10 with TimedMessage followed by askDialog (t02_timed): the box was owned by
           the timed dialog as it ended.  A box closed that way is shown again without an owner; a window that is no
           longer displayable is not taken as owner. */
        SwingUtilities.invokeLater(()->{Window owner=KeyboardFocusManager.getCurrentKeyboardFocusManager().getActiveWindow();if(owner!=null&&(!owner.isDisplayable()||!owner.isShowing()))owner=null;
            int n;while(true){n=JOptionPane.showOptionDialog(owner,at(a,1),at(a,2),JOptionPane.DEFAULT_OPTION,icon,messageIcon(icon),names,names[0]);if(n<0&&owner!=null&&!owner.isDisplayable()&&!closed){owner=null;continue;}break;}
            int answer=n>=0?ids[n]:Arrays.stream(ids).anyMatch(i->i==2)?2:ids[0];fire("-"+token,"MSGBOX",token,s(answer),"");});
        return "1";
    }
    private static String text(Control c){
        if(c.advanced instanceof CommonControls.Status st)return st.op("text","0","","");
        if(c.main instanceof JTextComponent t)return t.getText();
        if(c.main instanceof JList<?> l)return Objects.toString(l.getSelectedValue(),"");
        if(c.main instanceof JComboBox<?> b)return Objects.toString(b.isEditable()?b.getEditor().getItem():b.getSelectedItem(),"");
        return c.text;
    }
    private void setText(Dialog d,Control c,String a){
        c.text=a;
        if(c.advanced instanceof CommonControls.Status st){st.op("setText","0",a,"");return;}
        if(c.main instanceof JTextComponent t){c.mute=true;try{t.setText(a);t.setCaretPosition(0);}finally{c.mute=false;}cmd(d,c,0x400,false);cmd(d,c,0x300,false);}
        else if(c.main instanceof AbstractButton b)b.setText(c.ownerDraw?"":label(a));
        else if(c.main instanceof JLabel l)l.setText(c.ownerDraw?"":label(a));
        else if(c.main instanceof JComboBox<?> b){c.mute=true;try{b.setSelectedItem(a);}finally{c.mute=false;}}
        else if(c.kind.equals("GROUP")){if(c.main.getBorder() instanceof javax.swing.border.TitledBorder title){title.setTitle(label(a));c.main.repaint();}else c.main.setBorder(BorderFactory.createTitledBorder(label(a)));}
        else throw unsupported("setText "+c.kind);
    }
    private static String rect(Component c,boolean client){Rectangle r=c.getBounds();if(client)return "0 0 "+r.width+" "+r.height;Point p=c.isShowing()?c.getLocationOnScreen():r.getLocation();return p.x+" "+p.y+" "+(p.x+r.width)+" "+(p.y+r.height);}
    private String op(Dialog d,Control c,String name,String a,String b,String z){
        JComponent m=c==null?d.panel:c.main,v=c==null?d.panel:c.view;
        if(c!=null&&m instanceof JScrollBar bar&&name.startsWith("sb."))return scrollOp(c,bar,name,a,b);
        if(c!=null&&c.advanced!=null){
            String prefix=switch(c.kind){case "LISTVIEW"->"lv.";case "TREEVIEW"->"tv.";case "REBAR"->"rb.";case "TOOLBAR"->"tb.";case "STATUSBAR"->"sb.";case "UPDOWN"->"ud.";case "MONTHCALENDAR"->"mc.";case "DATETIMEPICKER"->"dtp.";default->"tab.";};
            if((name.startsWith("cd.")||name.equals("editCancel"))&&(c.advanced instanceof Views.ListView||c.advanced instanceof Views.TreeView))return c.advanced.op(name,a,b,z);
            if(name.startsWith(prefix)){String result=c.advanced.op(name.substring(prefix.length()),a,b,z);c.main=c.advanced.main();if(c.advanced instanceof CommonControls.Toolbar||c.advanced instanceof CommonControls.Status||c.advanced instanceof Rebar)dock(d);return result;}
            if(name.equals("icons")&&(c.advanced instanceof CommonControls.Toolbar||c.advanced instanceof Views.ListView||c.advanced instanceof Views.TreeView||c.advanced instanceof Views.Tabs)){String result=c.advanced.op(name,a,b,z);if(c.advanced instanceof CommonControls.Toolbar)dock(d);return result;}
        }
        if(c!=null&&c.kind.equals("BUTTON")&&(name.equals("icons")||name.equals("ilAlign"))){
            if(c.buttonIcons==null){c.buttonIcons=new RasterIcons(this::decodeImage);c.main.addFocusListener(new FocusAdapter(){public void focusGained(FocusEvent e){buttonImages(c);}public void focusLost(FocusEvent e){buttonImages(c);}});}
            if(name.equals("icons"))c.buttonIcons.set(a,b);
            else{c.ilAlign=a;String[] q=b.split(" +");c.ilMargin=b.isEmpty()?new Insets(0,0,0,0):new Insets(num(q[1]),num(q[0]),num(q[3]),num(q[2]));}
            buttonImages(c);return "1";
        }
        switch(name){
            case "dropFiles":if(!a.equals("0")&&!a.isEmpty())d.subs.add("0.DROPFILES");else d.subs.remove("0.DROPFILES");refreshDropTargets();return "1";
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
            case "reposition":{if(c!=null||d.parent!=null)return "0";Component window=d.window==null?d.panel:d.window;Rectangle area;
                if(headless)area=new Rectangle(0,0,1024,768);else{GraphicsConfiguration gc=window.getGraphicsConfiguration();area=new Rectangle(gc.getBounds());Insets in=Toolkit.getDefaultToolkit().getScreenInsets(gc);area.x+=in.left;area.y+=in.top;area.width-=in.left+in.right;area.height-=in.top+in.bottom;}
                window.setLocation(Math.max(area.x,Math.min(window.getX(),area.x+area.width-window.getWidth())),Math.max(area.y,Math.min(window.getY(),area.y+area.height-window.getHeight())));geometry(d,false);return "0";}
            case "move":if(c==null){if(d.window!=null)d.window.setLocation(num(a),num(b));else if(d.parent!=null)d.root.setLocation(num(a),num(b));else v.setLocation(num(a),num(b));geometry(d,false);}else{int x=num(a),y=num(b);if(c.parentCtl!=null){Point parent=SwingUtilities.convertPoint(c.parentCtl.view,0,0,v.getParent());Insets in=c.parentCtl.view.getInsets();x+=parent.x+in.left;y+=parent.y+in.top;}v.setLocation(x,y);}return "1";
            case "size":if(c==null)resize(d,num(a),num(b),false);else{v.setSize(num(a),c.kind.equals("COMBO")&&!has(c.opts,"SIMPLE")?v.getHeight():num(b));layoutPages(d);}return "1";
            case "sizing":if(c!=null)return "0";String[] bounds=a.trim().split(" +");if(bounds.length!=4)throw new IllegalArgumentException("sizing rectangle");op(d,null,"move",bounds[0],bounds[1],"");resize(d,num(bounds[2])-num(bounds[0]),num(bounds[3])-num(bounds[1]),false);return "1";
            case "ra.init":if(c!=null)return "0";Map<String,JComponent> controls=new LinkedHashMap<>();d.controls.forEach((id,k)->{if(k.parentCtl==null)controls.put(id,k.view);});d.resizeRules=new ResizeRules(d.panel,controls,a);if(d.window!=null)d.window.setResizable(true);applyLimits(d);return "1";
            case "ra.limits":if(d.resizeRules==null)return "0";d.resizeRules.limits(ResizeRules.Json.read(a),ResizeRules.Json.read(b));applyLimits(d);return "1";
            case "ra.page":if(c==null||!(c.main instanceof JTabbedPane)||!dialogs.containsKey(a)||dialogs.get(a).parent!=d)return "0";if(!d.pages.containsKey(c.id))((JTabbedPane)c.main).addChangeListener(e->layoutPages(d));
                List<String> pageKeys=d.pages.computeIfAbsent(c.id,k->new ArrayList<>());if(!pageKeys.contains(a))pageKeys.add(a);layoutPages(d);return "1";
            case "mouseSub":if(!MOUSE_NAMES.contains(a))return "0";d.mouseSubs.add((c==null?"0":c.id)+"."+a);return "1";
            case "mouse":return mouseOp(new Target(d,c),a,b);
            case "top":if(d.window!=null)d.window.toFront();dialogs.remove(d.key);dialogs.put(d.key,d);if(d.visible)activate(d,"ACTIVE");return "1";
            case "closeBox":d.closeBox=!a.equals("0");return "1";
            case "default":d.def=a;defaultButton(d);return "1";
            case "tabStop":m.setFocusable(a.equals("1"));return "1";
            case "tab":if(a.equals("1"))KeyboardFocusManager.getCurrentKeyboardFocusManager().focusNextComponent();else KeyboardFocusManager.getCurrentKeyboardFocusManager().focusPreviousComponent();return "1";
            case "textSize":FontMetrics f=m.getFontMetrics(m.getFont());return f.stringWidth(a)+" "+f.getHeight();
            case "idealSize":Dimension sz=m.getPreferredSize();return sz.width+" "+sz.height;
            case "rowHeight":if(m instanceof JTable t)return s(t.getRowHeight());if(m instanceof JTree t)return s(t.getRowHeight()>0?t.getRowHeight():t.getFontMetrics(t.getFont()).getHeight());if(m instanceof JList<?> l)return s(l.getFixedCellHeight()>0?l.getFixedCellHeight():l.getFontMetrics(l.getFont()).getHeight());break;
            case "scrollPos":if(v instanceof JScrollPane pane){JScrollBar bar=a.equals("H")?pane.getHorizontalScrollBar():pane.getVerticalScrollBar();int old=bar.getValue();if(!b.isEmpty())bar.setValue(num(b));return s(old);}break;
            case "color":{
                // The Rexx layer emits either a palette hex value or CSS rgb()
                // from a COLORREF, not a Java integer literal.
                Color bg=Gdi.color(a,null),fg=Gdi.color(b,null);
                boolean decorated=v.getParent() instanceof Gdi.Panel host&&host.controlBackdrops.containsKey(v);
                if(bg!=null){
                    m.setBackground(bg);
                    if(!decorated)m.setOpaque(true);
                    if(v instanceof JScrollPane pane)pane.getViewport().setBackground(bg);
                }
                if(fg!=null){
                    m.setForeground(fg);
                    if(m.getBorder() instanceof javax.swing.border.TitledBorder title)title.setTitleColor(fg);
                }
                if(m instanceof JComboBox<?> combo&&combo.isEditable()){
                    Component editor=combo.getEditor().getEditorComponent();
                    if(bg!=null)editor.setBackground(bg);
                    if(fg!=null)editor.setForeground(fg);
                }
                v.repaint();return "1";
            }
            case "font":{Font updated=StandardControls.cssFont(m.getFont(),a,b,z);m.setFont(updated);v.setFont(updated);if(c==null)d.font=updated;v.revalidate();v.repaint();return "1";}
            case "gbAlign":if(c!=null&&c.kind.equals("GROUP")&&m.getBorder() instanceof javax.swing.border.TitledBorder title){title.setTitleJustification(a.equals("RIGHT")?javax.swing.border.TitledBorder.RIGHT:a.equals("CENTER")?javax.swing.border.TitledBorder.CENTER:javax.swing.border.TitledBorder.LEFT);m.repaint();return "1";}return "0";
            case "grandChild":if(c==null||c.grandChild)return "1";c.grandChild=true;c.gcTab=a.equals("1");JTextComponent edit=StandardControls.edit(m);Component gc=edit==null?m:edit;gc.setFocusTraversalKeysEnabled(false);gc.addFocusListener(new FocusAdapter(){public void focusLost(FocusEvent e){if(dialogs.containsKey(d.key)&&d.visible&&v.isVisible()&&!e.isTemporary())fire(d.key,"GC",c.id,"killfocus","");}});return "1";
            case "setParent":{Control parent=d.controls.get(a);if(c==null||parent==null||parent==c)return "0";for(Control k=parent;k!=null;k=k.parentCtl)if(k==c)return "0";c.parentCtl=parent;if(v.getParent()==d.panel)d.panel.setComponentZOrder(v,0);d.panel.repaint();return "1";}
            case "pad":{if(!a.isEmpty()){if(v.getClientProperty("oodialog.padding") == null)v.putClientProperty("oodialog.originalBorder",v.getBorder());Insets pad=StandardControls.padding(a);v.putClientProperty("oodialog.padding",pad);v.setBorder(BorderFactory.createCompoundBorder((javax.swing.border.Border)v.getClientProperty("oodialog.originalBorder"),BorderFactory.createEmptyBorder(pad.top,pad.left,pad.bottom,pad.right)));v.revalidate();v.repaint();}Insets pad=(Insets)v.getClientProperty("oodialog.padding");if(pad==null)pad=new Insets(0,0,0,0);return pad.left+" "+pad.top+" "+pad.right+" "+pad.bottom;}
            case "tabStops":if(c==null)return "0";c.tabStops=Arrays.stream(a.trim().split(" +")).filter(x->!x.isEmpty()).mapToInt(Integer::parseInt).filter(x->x>0).sorted().toArray();m.revalidate();m.repaint();return "1";
            case "optUid":if(c==null||!valid(num(a),c.optionIds.size()))return "0";int oi=num(a);if(c.optionIds.get(oi)==0)c.optionIds.set(oi,++c.nextOption);return s(c.optionIds.get(oi));
            case "optAt":if(m instanceof JList<?> l){Point point=new Point(num(a),num(b));boolean inside=point.x>=0&&point.y>=0&&point.x<v.getWidth()&&point.y<v.getHeight();Point in=SwingUtilities.convertPoint(v,point,l);return l.locationToIndex(in)+" "+yes(inside);}if(m instanceof JComboBox<?> cb)return cb.getSelectedIndex()+" "+yes(num(a)>=0&&num(b)>=0&&num(a)<v.getWidth()&&num(b)<v.getHeight());break;
            case "lineOf":case "lineStart":case "lineLen":{JTextComponent t=StandardControls.edit(m);if(t==null)break;int i=a.isEmpty()?-1:num(a);return s(name.equals("lineOf")?StandardControls.lineOf(t,i):name.equals("lineStart")?StandardControls.lineStart(t,i):StandardControls.lineLen(t,i));}
            case "tabSize":if(StandardControls.edit(m) instanceof JTextArea area){area.setTabSize(Math.max(1,num(a)));return "1";}if(StandardControls.edit(m)!=null)return "1";break;
            case "pointFont":{Font fnt=font(a,b).deriveFont((z.contains("B")?Font.BOLD:0)|(z.contains("I")?Font.ITALIC:0));m.setFont(fnt);v.setFont(fnt);if(c==null)d.font=fnt;v.revalidate();v.repaint();return "1";}
            case "childAt":if(!new Rectangle(0,0,d.panel.getWidth(),d.panel.getHeight()).contains(num(a),num(b)))return "";   // dev25: outside the dialog: no window (the layer answers 0)
                for(int i=d.all.size()-1;i>=0;i--){Control k=d.all.get(i);if(!k.id.equals("-1")&&k.view.isVisible()&&k.view.getBounds().contains(num(a),num(b)))return k.id;}return "0";
            case "sel":{JTextComponent t=StandardControls.edit(m);if(t!=null)return (t.getSelectionStart()+1)+" "+(t.getSelectionEnd()+1);break;}
            case "replaceSel":{JTextComponent t=StandardControls.edit(m);if(t!=null){t.replaceSelection(a);return "1";}break;}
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
                if(c!=null){
                    if(!(c.view.getParent() instanceof Gdi.Panel host)||!SwingUtilities.isDescendingFrom(c.view,d.panel))return "0";
                    return yes(host.controlBackdrop(c.view,image,has(b,"STRETCH"),has(b,"TILE")||b.isEmpty()));
                }
                d.panel.backdrop=image;d.panel.tile=has(b,"TILE");d.panel.stretch=!d.panel.tile;   // dev31: without TILE the picture fills the dialog, as Windows and the page (v0.43.3)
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
    private static int insert(Control c,int i,String text){List<String> all=items(c);if(has(c.opts,"SORT")&&i<0){i=0;while(i<all.size()&&all.get(i).compareToIgnoreCase(text)<=0)i++;}else if(i<0||i>all.size())i=all.size();
        c.mute=true;try{if(c.main instanceof JList<?>)list(c).add(i,text);else {JComboBox<String> b=combo(c);int sel=b.getSelectedIndex();b.insertItemAt(text,i);if(sel<0)b.setSelectedIndex(-1);}c.optionIds.add(i,0);}finally{c.mute=false;}return i;}
    private static int find(Control c,String text,int start,boolean exact){List<String> l=items(c);String wanted=text.toLowerCase(Locale.ROOT);for(int n=0;n<l.size();n++){int k=Math.floorMod(start+1+n,l.size());String v=l.get(k).toLowerCase(Locale.ROOT);if(exact?v.equals(wanted):v.startsWith(wanted))return k;}return -1;}
    private static int selected(Control c){return c.main instanceof JList<?> l?l.getSelectedIndex():combo(c).getSelectedIndex();}
    private static int select(Control c,int i){i=valid(i,items(c).size())?i:-1;c.mute=true;try{if(c.main instanceof JList<?> l)l.setSelectedIndex(i);else combo(c).setSelectedIndex(i);}finally{c.mute=false;}return i;}
    private static void setCheckState(Control c,AbstractButton b,int state){
        c.state=state;
        if(b instanceof StandardControls.TriCheck tri)tri.setCheckState(state);
        else b.setSelected(state==1);
    }
    private String msg(Dialog d,Control c,int n,int w,int l){
        switch(n){case 0x2005:{boolean old=c.unicode;c.unicode=w!=0;return yes(old);}case 0x2006:return yes(c.unicode);case 0x2007:{int old=c.ccVersion==0?6:c.ccVersion;c.ccVersion=w;return s(old);}case 0x2008:return s(c.ccVersion==0?6:c.ccVersion);default:break;}
        if(c.advanced!=null)return c.advanced.msg(n,w,l);
        if(c.main instanceof AbstractButton b)return switch(n){
            case 0xF5->{b.doClick(0);yield "0";}
            case 0xF0->s(has(c.opts,"3STATE")?c.state:b.isSelected()?1:0);
            case 0xF1->{setCheckState(c,b,w);yield "0";}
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
            case 0xC5->{if(c.textLimit!=null)c.textLimit.maximum=Math.max(0,w);yield "0";}
            case 0xC6->yes(c.textLimit.undo!=null);
            case 0xC7->{if(c.textLimit.undo==null)yield "0";String now=t.getText();c.mute=true;try{t.setText(c.textLimit.undo);t.setCaretPosition(0);}finally{c.mute=false;}c.textLimit.undo=now;c.textLimit.typing=false;c.modified=true;yield "1";}
            // dev23: WM_COPY, WM_CUT and WM_PASTE use the clipboard WindowsClipboard uses (one clipboard, as on Windows)
            case 0x301->{clipboard("set",Objects.toString(t.getSelectedText(),""));yield "0";}
            case 0x300,0x302->{if(n==0x300)clipboard("set",Objects.toString(t.getSelectedText(),""));c.mute=true;try{t.replaceSelection(n==0x300?"":clipboard("get",""));}finally{c.mute=false;}c.modified=true;yield "0";}
            case 0xCE->s(c.view instanceof JScrollPane p?p.getViewport().getViewPosition().y/Math.max(1,t.getFontMetrics(t.getFont()).getHeight()):0);
            case 0xB6->{if(!(c.view instanceof JScrollPane p))yield "0";Point q=p.getViewport().getViewPosition();FontMetrics fm=t.getFontMetrics(t.getFont());q.translate(w*Math.max(1,fm.charWidth('m')),l*fm.getHeight());Dimension ext=p.getViewport().getExtentSize();q.x=Math.max(0,Math.min(q.x,Math.max(0,t.getWidth()-ext.width)));q.y=Math.max(0,Math.min(q.y,Math.max(0,t.getHeight()-ext.height)));p.getViewport().setViewPosition(q);yield "1";}
            case 0xD3->{Insets margin=t.getMargin();if(margin==null)margin=new Insets(0,0,0,0);if(w==0xffff||(w==0&&l==0xffff))t.setMargin(null);else t.setMargin(new Insets(margin.top,(w&1)!=0?l&65535:margin.left,margin.bottom,(w&2)!=0?l>>>16:margin.right));yield "0";}
            case 0xD4->{Insets margin=t.getMargin();yield s(margin==null?0:(margin.right<<16)|margin.left);}
            case 0xCC->{if(t instanceof StandardControls.EditField field)field.mask(w);yield "0";}
            case 0xD2->s(t instanceof JPasswordField field?field.getEchoChar():0);
            case 0xB5->StandardControls.scrollEdit(c.view,t,w,false);
            case 0xB7->StandardControls.scrollEdit(c.view,t,0,true);
            default->throw unsupported("edit message "+n);
        };
        if(c.main instanceof JList<?>||c.main instanceof JComboBox<?>){
            boolean lb=c.main instanceof JList<?>;int count=items(c).size();
            if(n==(lb?0x188:0x147))return s(selected(c));
            if(n==(lb?0x186:0x14E))return s(select(c,w));
            if(n==(lb?0x18B:0x146))return s(count);
            if(n==(lb?0x182:0x144)){if(!valid(w,count))return "-1";c.mute=true;try{if(lb)list(c).remove(w);else combo(c).removeItemAt(w);c.optionIds.remove(w);}finally{c.mute=false;}return s(count-1);}
            if(n==(lb?0x184:0x14B)){c.mute=true;try{if(lb)list(c).clear();else combo(c).removeAllItems();c.optionIds.clear();}finally{c.mute=false;}return "0";}
            if(lb&&n==0x195){((JList<?>)c.main).setFixedCellWidth(w>0?w:-1);return "0";}
            if(lb&&n==0x19B){JList<?> j=(JList<?>)c.main;if(j.getSelectionMode()==ListSelectionModel.SINGLE_SELECTION)return "-1";int first=Math.min(count,l&65535),last=Math.min(count-1,l>>>16);c.mute=true;try{if(first<=last){if(w!=0)j.addSelectionInterval(first,last);else j.removeSelectionInterval(first,last);}}finally{c.mute=false;}return "0";}
            if(!lb&&n==0x15B){Object child=combo(c).getAccessibleContext().getAccessibleChild(0);return s(child instanceof javax.swing.plaf.basic.ComboPopup popup?Math.max(0,popup.getList().getFirstVisibleIndex()):0);}
            if(!lb&&n==0x15D)return s(c.horizontalExtent);
            if(!lb&&n==0x15E){c.horizontalExtent=w;return "0";}
            if(lb&&n==0x193)return s(c.horizontalExtent);
            if(lb&&n==0x194){c.horizontalExtent=Math.max(0,w);((JList<?>)c.main).setFixedCellWidth(c.horizontalExtent==0?-1:c.horizontalExtent);return "0";}
            if(!lb&&n==0x142){JTextComponent t=StandardControls.edit(c.main);if(t!=null){int length=t.getDocument().getLength(),start=l&0xffff,end=l>>>16;t.select(Math.min(length,start),end==0xffff?length:Math.min(length,end));}return "1";}
            if(lb&&n==0x18E)return s(Math.max(0,((JList<?>)c.main).getFirstVisibleIndex()));
            if(lb&&n==0x197){if(valid(w,count))((JList<?>)c.main).ensureIndexIsVisible(w);return "0";}
            if(lb&&n==0x1A0){((JList<?>)c.main).setFixedCellHeight(Math.max(1,l));return "0";}
            if(lb&&n==0x1A1){JList<?> j=(JList<?>)c.main;return s(j.getFixedCellHeight()>0?j.getFixedCellHeight():j.getFontMetrics(j.getFont()).getHeight());}
            if(!lb&&n==0x157)return yes(combo(c).isPopupVisible());
            if(!lb&&n==0x14F){if(!headless&&combo(c).isShowing())combo(c).setPopupVisible(w!=0);return "1";}
            if(lb&&n==0x190)return s(((JList<?>)c.main).getSelectedIndices().length);
            if(lb&&n==0x187)return yes(((JList<?>)c.main).isSelectedIndex(w));
            if(lb&&n==0x185){JList<?> j=(JList<?>)c.main;c.mute=true;try{if(l<0){if(w!=0&&count>0)j.setSelectionInterval(0,count-1);else j.clearSelection();}else if(w!=0)j.addSelectionInterval(l,l);else j.removeSelectionInterval(l,l);}finally{c.mute=false;}return "0";}
            throw unsupported("list/combo message "+n);
        }
        if(c.main instanceof JSlider slider){
            c.mute=true;try{return switch(n){
                case 0x400->s(slider.getValue());case 0x401->s(slider.getMinimum());case 0x402->s(slider.getMaximum());
                case 0x405->{slider.setValue(l);yield "0";}
                case 0x406->{int min=l&65535,max=l>>>16;slider.setMinimum(min);slider.setMaximum(max);((Trackbar)slider).cleared(false);yield "0";}
                case 0x407->{slider.setMinimum(l);((Trackbar)slider).cleared(false);yield "0";}case 0x408->{slider.setMaximum(l);((Trackbar)slider).cleared(false);yield "0";}
                case 0x415->{int old=trackPage(c,slider);c.page=l;c.pageSet=true;yield s(old);}case 0x416->s(trackPage(c,slider));
                case 0x417->{int old=c.line;c.line=l;yield s(old);}case 0x418->s(c.line);
                case 0x40A->{c.selStart=l&65535;c.selEnd=l>>>16;yield "0";}
                case 0x40B->{c.selStart=l;yield "0";}case 0x40C->{c.selEnd=l;yield "0";}
                case 0x411->s(c.selStart);case 0x412->s(c.selEnd);case 0x413->{c.selStart=c.selEnd=0;yield "0";}
                case 0x414->{c.tickFrequency=Math.max(0,w);((Trackbar)slider).cleared(false);yield "0";}
                case 0x404->{if(l<slider.getMinimum()||l>slider.getMaximum())yield "0";c.ticks.add(l);yield "1";}
                case 0x409->{c.ticks.clear();((Trackbar)slider).cleared(true);yield "0";}
                case 0x403->((Trackbar)slider).tick(w,c.ticks);
                case 0x410->((Trackbar)slider).count(c.ticks);
                default->throw unsupported("trackbar message "+n);
            };}finally{if(n==0x404||n>=0x406&&n<=0x40C||n==0x413||n==0x414)((Trackbar)slider).configure(c.ticks,c.tickFrequency,c.selStart,c.selEnd);c.mute=false;}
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
            case 0x409->{p.setForeground(StandardControls.bgr(w==0xff000000?0x25b006:l));yield "0";}
            case 0x2001->{p.setBackground(StandardControls.bgr(l));yield "0";}
            default->throw unsupported("progress message "+n);
        };}
        throw unsupported("message "+n+" on "+c.kind);
    }
    private final Sounds sounds=new Sounds();
    private static double level(String text,double otherwise){try{double d=Double.parseDouble(text);return Double.isFinite(d)?d:otherwise;}catch(NumberFormatException e){return otherwise;}}
    @Override public void close(){sounds.stop("");edt(()->{for(Dialog d:new ArrayList<>(dialogs.values()))if(dialogs.containsKey(d.key))destroy(d);if(activePopup!=null)activePopup.setVisible(false);activePopup=null;gdiTimer.stop();if(!headless){KeyboardFocusManager.getCurrentKeyboardFocusManager().removeKeyEventDispatcher(keyDispatcher);Toolkit.getDefaultToolkit().removeAWTEventListener(mouseListener);}keysDown.clear();drops.close();delivery.close();events.clear();images.clear();decodedImages.clear();closed=true;return null;});}
}
