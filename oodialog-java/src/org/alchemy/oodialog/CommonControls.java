/*
 * ooDialog Java common controls. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;

import javax.swing.*;
import javax.swing.event.*;
import java.awt.*;
import java.awt.event.*;
import java.awt.image.BufferedImage;
import java.time.*;
import java.time.format.*;
import java.util.*;
import java.util.List;
import java.util.function.*;

final class CommonControls {
    static final String FS=Views.SEP;
    static String s(int n){return Integer.toString(n);}
    static int n(String x){return Views.n(x);}
    static String yes(boolean b){return b?"1":"0";}
    static boolean has(String x,String word){return Views.has(x,word);}
    static String rect(Rectangle r){return r.x+" "+r.y+" "+(r.x+r.width)+" "+(r.y+r.height);}
    static String iso(LocalDate d){return d==null?"":d+"T00:00:00";}
    static LocalDate day(String s){return s.isEmpty()?null:LocalDate.parse(s.substring(0,10));}
    // Use the JVM FORMAT locale (its regional setting), keeping the year
    // unambiguous and independent of the ISO date on the Rexx wire.
    static String regionalPattern(Locale locale,boolean time,boolean longDate){
        java.text.DateFormat format=time?java.text.DateFormat.getTimeInstance(java.text.DateFormat.MEDIUM,locale):
            java.text.DateFormat.getDateInstance(longDate?java.text.DateFormat.FULL:java.text.DateFormat.SHORT,locale);
        String p=((java.text.SimpleDateFormat)format).toPattern();
        StringBuilder out=new StringBuilder();boolean quoted=false;
        for(int i=0;i<p.length();){
            char ch=p.charAt(i);
            if(ch=='\''){quoted=!quoted;out.append(ch);i++;continue;}
            int j=i+1;while(j<p.length()&&p.charAt(j)==ch)j++;
            out.append(!quoted&&ch=='y'?"yyyy":p.substring(i,j));i=j;
        }
        return out.toString();
    }
    // Tokenise the default for the existing CANPARSE field protocol.
    static String windowsPattern(String p){
        StringBuilder out=new StringBuilder();boolean quoted=false;
        for(int i=0;i<p.length();){
            char ch=p.charAt(i);
            if(ch=='\''){quoted=!quoted;out.append(ch);i++;continue;}
            int j=i+1;while(j<p.length()&&p.charAt(j)==ch)j++;
            if(!quoted&&ch=='E')out.append(j-i>=4?"dddd":"ddd");
            else if(!quoted&&ch=='a')out.append("tt");
            else if(!quoted&&ch=='G')out.append("g");
            else out.append(p,i,j);
            i=j;
        }
        return out.toString();
    }

    abstract static class Control extends JPanel implements Views.View {
        Control(LayoutManager layout){super(layout);}
        public JComponent main(){return this;}
        public JComponent component(){return this;}
        public String msg(int m,int w,int l){throw Views.missing(getClass().getSimpleName()+" message "+m);}
        public void dispose(){}
        void enableChildren(boolean enabled){for(Component c:getComponents())c.setEnabled(enabled);}
        @Override public void setEnabled(boolean enabled){super.setEnabled(enabled);enableChildren(enabled);}
    }
    static final class Toolbar extends Control {
        static final class Button {
            int cmd,image;String text;Set<String> style,state;
            Button(String[] p){cmd=n(p[0]);text=p[1];style=words(p[2].isEmpty()?"BUTTON":p[2]);state=words(p[3]);image=p[4].isEmpty()?-1:n(p[4]);}
            String wire(){return String.join(FS,s(cmd),text,String.join(" ",style),String.join(" ",state),s(image));}
        }
        final List<Button> buttons=new ArrayList<>();
        final IntConsumer click;final Function<String,BufferedImage> images;
        final RasterIcons icons;final Views.Notice note;final boolean adjustable;
        Toolbar(String opts,IntConsumer click,Function<String,BufferedImage> images,Views.Notice note){super(new FlowLayout(FlowLayout.LEFT,2,2));setName("ood-tb");this.click=click;this.images=images;this.note=note;adjustable=has(opts,"CCS_ADJUSTABLE");this.icons=new RasterIcons(images);setBorder(BorderFactory.createEtchedBorder());wireBlank(this);}
        String at(MouseEvent e,int cmd){Point p=e.getPoint();Component c=e.getComponent();if(c.isShowing())SwingUtilities.convertPointToScreen(p,c);else for(Component q=c;q!=null;q=q.getParent())p.translate(q.getX(),q.getY());return cmd+FS+p.x+" "+p.y;}
        void wireBlank(JComponent target){target.addMouseListener(new MouseAdapter(){
            public void mousePressed(MouseEvent e){if(SwingUtilities.isRightMouseButton(e)&&e.getClickCount()==2)note.send("TBRDBLCLK",at(e,-1));}
            public void mouseReleased(MouseEvent e){if(SwingUtilities.isRightMouseButton(e))note.send("TBRCLICK",at(e,-1));}
            public void mouseClicked(MouseEvent e){if(SwingUtilities.isLeftMouseButton(e)){note.send("TBCLICK",at(e,-1));if(adjustable&&e.getClickCount()==2)note.send("TBCUSTOMIZE","");}}
        });}
        void beforeButton(MouseEvent e,AbstractButton widget,int cmd){
            if(e.getID()==MouseEvent.MOUSE_RELEASED&&SwingUtilities.isLeftMouseButton(e)&&widget.getModel().isPressed())note.send("RELEASED","");
            if(e.getID()==MouseEvent.MOUSE_PRESSED&&SwingUtilities.isRightMouseButton(e)&&e.getClickCount()==2)note.send("TBRDBLCLK",at(e,cmd));
        }
        void afterButton(MouseEvent e,int cmd){
            if(e.getID()==MouseEvent.MOUSE_RELEASED&&SwingUtilities.isRightMouseButton(e))note.send("TBRCLICK",at(e,cmd));
            if(e.getID()==MouseEvent.MOUSE_CLICKED&&SwingUtilities.isLeftMouseButton(e))note.send("TBCLICK",at(e,cmd));
        }
        AbstractButton button(Button b){
            if(b.style.contains("CHECK")||b.style.contains("CHECKGROUP"))return new JToggleButton(b.text){
                protected void processMouseEvent(MouseEvent e){beforeButton(e,this,b.cmd);super.processMouseEvent(e);afterButton(e,b.cmd);}
            };
            return new JButton(b.text){
                protected void processMouseEvent(MouseEvent e){beforeButton(e,this,b.cmd);super.processMouseEvent(e);afterButton(e,b.cmd);}
            };
        }
        static Set<String> words(String x){Set<String> r=new LinkedHashSet<>();for(String w:x.toUpperCase(Locale.ROOT).split(" +"))if(!w.isEmpty())r.add(w);return r;}
        Button by(int cmd){for(Button b:buttons)if(b.cmd==cmd&&!b.style.contains("SEP"))return b;return null;}
        Icon icon(int index,String type){
            return type.equals("NORMAL")?icons.get(index,type):icons.exact(index,type);
        }
        void render(){
            removeAll();
            for(int i=0;i<buttons.size();i++){
                int at=i;Button b=buttons.get(i);if(b.state.contains("HIDDEN"))continue;
                if(b.style.contains("SEP")){JSeparator sep=new JSeparator(SwingConstants.VERTICAL);sep.setName("ood-tbsep");sep.setPreferredSize(new Dimension(5,20));wireBlank(sep);add(sep);continue;}
                AbstractButton widget=button(b);
                widget.putClientProperty("toolbar.button",b);widget.setMargin(new Insets(1,5,1,5));widget.setEnabled(isEnabled()&&b.state.contains("ENABLED"));widget.setSelected(b.state.contains("CHECKED")||b.state.contains("PRESSED"));
                widget.setIcon(icon(b.image,"NORMAL"));widget.setDisabledIcon(icon(b.image,"DISABLED"));widget.setRolloverIcon(icon(b.image,"HOT"));widget.setPressedIcon(icon(b.image,"PRESSED"));
                widget.addActionListener(e->{
                    if(b.style.contains("CHECKGROUP")){
                        int lo=at,hi=at;while(lo>0&&buttons.get(lo-1).style.contains("CHECKGROUP"))lo--;while(hi+1<buttons.size()&&buttons.get(hi+1).style.contains("CHECKGROUP"))hi++;
                        for(int k=lo;k<=hi;k++)buttons.get(k).state.remove("CHECKED");b.state.add("CHECKED");for(Component child:getComponents())if(child instanceof AbstractButton aw){Object ref=aw.getClientProperty("toolbar.button");if(ref instanceof Button bb)aw.setSelected(bb.state.contains("CHECKED"));}
                    }else if(b.style.contains("CHECK")){if(!b.state.remove("CHECKED"))b.state.add("CHECKED");widget.setSelected(b.state.contains("CHECKED"));}
                    click.accept(b.cmd);
                });add(widget);
            }
            revalidate();repaint();
        }
        @Override void enableChildren(boolean enabled){if(buttons!=null)render();}
        public String op(String name,String a,String b,String z){
            Button x=null;int k=0;
            if(!name.equals("icons")&&!name.equals("height")&&!name.equals("count")){k=n(a);x=by(k);}
            switch(name){
                case "insert":String[] p=b.split(FS,-1);if(p.length!=5)throw new IllegalArgumentException("toolbar record");buttons.add(k<0||k>=buttons.size()?buttons.size():k,new Button(p));render();return "1";
                case "delete":if(k<0||k>=buttons.size())return "0";buttons.remove(k);break;
                case "count":return s(buttons.size());case "indexOf":return s(buttons.indexOf(x));
                case "get":return k>=0&&k<buttons.size()?buttons.get(k).wire():"";
                case "byCmd":return x==null?"":x.wire();
                case "setText":if(x==null)return "0";x.text=b;break;
                case "setImage":if(x==null)return "0";x.image=n(b);break;
                case "setState":if(x==null)return "0";if(z.equals("1"))x.state.add(b);else x.state.remove(b);break;
                case "has":return yes(x!=null&&x.state.contains(b));
                case "height":return s(getHeight());
                case "icons":icons.set(a,b);break;
                default:throw Views.missing("tb."+name);
            }
            render();return "1";
        }
    }
    static final class Status extends Control {
        static final class Part extends JLabel {int edge;Part(int e){super("");edge=e;setName("ood-stbpart");setBorder(BorderFactory.createEmptyBorder(2,5,2,5));}}
        final List<Part> parts=new ArrayList<>();final Part simplePart=new Part(-1);
        final Function<String,BufferedImage> images;final Views.Notice note;boolean simple;int minHeight=22;String bk="";
        Status(Function<String,BufferedImage> images,Views.Notice note){super(null);setName("ood-stb");     // dev26: named for tests
            this.images=images;this.note=note;parts.add(new Part(-1));wire(this);render();}
        void wire(JComponent target){if(target.getClientProperty("status.wired")!=null)return;target.putClientProperty("status.wired",true);target.addMouseListener(new MouseAdapter(){public void mousePressed(MouseEvent e){Point at=SwingUtilities.convertPoint(target,e.getPoint(),Status.this);int part=0;if(simple)part=1;else for(int i=0;i<parts.size();i++)if(parts.get(i).getBounds().contains(at)){part=i+1;break;}String code=SwingUtilities.isRightMouseButton(e)?"SBR":SwingUtilities.isLeftMouseButton(e)?"SB":"";if(!code.isEmpty())note.send(code+(e.getClickCount()==2?"DBLCLK":"CLICK"),part+FS+at.x+" "+at.y);}});}

        void render(){removeAll();if(simple){wire(simplePart);add(simplePart);}else for(Part p:parts){wire(p);add(p);}doLayout();revalidate();repaint();}
        @Override public Dimension getPreferredSize(){return new Dimension(100,minHeight);}
        @Override public void doLayout(){
            int left=0;if(simple){simplePart.setBounds(0,0,getWidth(),getHeight());return;}
            for(Part p:parts){int right=p.edge<0?getWidth():Math.min(getWidth(),p.edge);p.setBounds(left,0,Math.max(0,right-left),getHeight());left=right;}
        }
        public String op(String name,String a,String b,String z){
            int i=0;if(Set.of("icon","setText","text","has","setTip","tip","rect").contains(name))i=n(a);
            Part p=i>=0&&i<parts.size()?parts.get(i):null;
            switch(name){
                case "setParts":{
                    if(a.isBlank())return "0";String[] q=a.trim().split(" +");List<Part> next=new ArrayList<>();
                    try{for(int k=0;k<q.length;k++){int edge=Integer.parseInt(q[k]);Part np=new Part(edge);if(k<parts.size()){Part old=parts.get(k);np.setText(old.getText());np.setToolTipText(old.getToolTipText());np.setIcon(old.getIcon());}next.add(np);}}catch(NumberFormatException ex){return "0";}
                    parts.clear();parts.addAll(next);render();return "1";
                }
                case "parts":return String.join(" ",parts.stream().map(x->s(x.edge)).toList());
                case "text":return i==255?simplePart.getText():p==null?"":p.getText();
                case "has":return yes(p!=null||i==255);
                case "setText":if(i==255||simple&&a.isEmpty())simplePart.setText(b);else if(p!=null)p.setText(b);else return "0";return "1";
                case "setTip":if(p==null)return "0";p.setToolTipText(b);return "1";
                case "tip":return p==null?"":Objects.toString(p.getToolTipText(),"");
                case "icon":if(p==null)return "0";BufferedImage img=b.isEmpty()?null:images.apply(b);p.setIcon(img==null?null:new ImageIcon(img.getScaledInstance(16,16,Image.SCALE_SMOOTH)));return "1";
                case "simple":boolean was=simple;simple=a.equals("1");render();if(was!=simple)note.send("SIMPLEMODECHANGE","");return "1";
                case "isSimple":return yes(simple);
                case "rect":doLayout();return p==null||simple?"":rect(p.getBounds());
                case "minHeight":minHeight=Math.max(0,n(a));return "1";
                case "bk":String old=bk;Color color=Gdi.color(a,UIManager.getColor("Panel.background"));bk=a;setBackground(color);return old;
                default:throw Views.missing("sb."+name);
            }
        }
    }
    static final class UpDown extends Control {
        int min=0,max=100,pos=0,buddy;boolean wrap,setInt;
        final Views.Notice note;final BiConsumer<Integer,Integer> update;
        List<int[]> accel=new ArrayList<>(List.of(new int[]{0,1},new int[]{2,5},new int[]{5,20}));
        final List<javax.swing.Timer> timers=new ArrayList<>();
        UpDown(String opts,int buddy,Views.Notice note,BiConsumer<Integer,Integer> update){
            super(new GridLayout(2,1));this.buddy=buddy;wrap=has(opts,"WRAP");setInt=has(opts,"BUDDYINT")||has(opts,"SETBUDDYINT");this.note=note;this.update=update;
            setName("ood-ud");                            // dev25: named as the page names it, for tests
            addButton("▴",1);addButton("▾",-1);
        }
        int increment(long ms){int v=1;for(int[] e:accel)if(ms>=e[0]*1000L)v=e[1];return v;}
        void adjust(int dir,long ms){long next=(long)pos+dir*(long)increment(ms);int value=next>max?(wrap?min:max):next<min?(wrap?max:min):(int)next;note.send("DELTAPOS",pos+FS+s(value-pos));set(value);}
        void set(int value){pos=Math.max(min,Math.min(max,value));if(setInt&&buddy!=0)update.accept(buddy,pos);}
        void addButton(String text,int dir){
            JButton b=new JButton(text);b.setMargin(new Insets(0,0,0,0));b.setFocusable(false);long[] started={0};boolean[] repeated={false};
            javax.swing.Timer timer=new javax.swing.Timer(100,e->{if(!b.getModel().isPressed()||!b.isEnabled()){((javax.swing.Timer)e.getSource()).stop();return;}repeated[0]=true;adjust(dir,(System.nanoTime()-started[0])/1_000_000);});
            timer.setInitialDelay(500);timers.add(timer);
            b.getModel().addChangeListener(e->{if(b.getModel().isPressed()&&b.getModel().isArmed()){if(!timer.isRunning()){started[0]=System.nanoTime();repeated[0]=false;timer.start();}}else timer.stop();});
            b.addActionListener(e->{if(!repeated[0])adjust(dir,0);repeated[0]=false;});add(b);
        }
        @Override public void dispose(){timers.forEach(javax.swing.Timer::stop);}
        public String op(String name,String a,String b,String z){return switch(name){
            case "range"->min+" "+max;
            case "buddy"->{int old=buddy;if(!a.isEmpty())buddy=n(a);yield s(old);}
            case "accel"->{List<int[]> next=new ArrayList<>();for(String row:a.split(";"))if(!row.isBlank()){String[] v=row.trim().split(" +");if(v.length!=2||n(v[0])<0||n(v[1])<1)throw new IllegalArgumentException("up-down acceleration");next.add(new int[]{n(v[0]),n(v[1])});}if(!next.isEmpty())accel=next;yield "1";}
            default->throw Views.missing("ud."+name);
        };}
        public String msg(int m,int w,int l){return switch(m){
            case 0x471->{int old=pos;set(l);yield s(old);}case 0x472->s(pos);
            case 0x46f->{min=Math.min(w,l);max=Math.max(w,l);set(pos);yield "0";}
            case 0x46d,0x46e->"10";default->super.msg(m,w,l);
        };}
    }
    static final class Month extends Control {
        LocalDate selected=LocalDate.now(),today=selected,min,max;YearMonth view=YearMonth.from(selected);
        static final List<String> MODES=List.of("month","year","decade","century");String mode="month";
        final Locale locale=Locale.getDefault(Locale.Category.FORMAT);
        int firstDay=java.time.temporal.WeekFields.of(locale).getFirstDayOfWeek().getValue()-1,delta=1;final boolean noToday,dayState;final Views.Notice note;
        final Map<YearMonth,Long> bold=new HashMap<>();
        final JPanel header=new JPanel(new BorderLayout()),grid=new JPanel(new GridLayout(7,7));
        final JButton prev=new JButton("‹"),next=new JButton("›"),footer=new JButton();
        final JLabel title=new JLabel("",SwingConstants.CENTER);final JButton[] cells=new JButton[42];
        Month(String opts,Views.Notice note){
            super(new BorderLayout());title.setName("ood-mc-title");grid.setName("ood-mc-grid");this.note=note;noToday=has(opts,"NOTODAY");dayState=has(opts,"DAYSTATE");
            prev.setMargin(new Insets(0,2,0,2));next.setMargin(new Insets(0,2,0,2));header.add(prev,BorderLayout.WEST);header.add(title);header.add(next,BorderLayout.EAST);
            add(header,BorderLayout.NORTH);add(grid);if(!noToday)add(footer,BorderLayout.SOUTH);releaseOn(this);releaseOn(header);releaseOn(title);releaseOn(grid);releaseOn(prev);releaseOn(next);releaseOn(footer);
            title.addMouseListener(new MouseAdapter(){public void mouseClicked(MouseEvent e){if(SwingUtilities.isLeftMouseButton(e)&&isEnabled()&&!mode.equals("century"))setMode(MODES.get(MODES.indexOf(mode)+1));}});
            prev.addActionListener(e->go(-1));next.addActionListener(e->go(1));footer.addActionListener(e->pick(today,true));render();
        }
        void releaseOn(JComponent c){c.addMouseListener(new MouseAdapter(){public void mouseReleased(MouseEvent e){note.send("RELEASED","");}});}
        LocalDate first(){LocalDate f=view.atDay(1);return f.minusDays(Math.floorMod(f.getDayOfWeek().getValue()-1-firstDay,7));}
        boolean inRange(LocalDate d){return (min==null||!d.isBefore(min))&&(max==null||!d.isAfter(max));}
        LocalDate clamp(LocalDate d){return min!=null&&d.isBefore(min)?min:max!=null&&d.isAfter(max)?max:d;}
        void showMonth(YearMonth m,boolean ask){boolean moved=!m.equals(view);view=m;render();if(moved&&ask&&dayState)note.send("GETDAYSTATE",iso(first().withDayOfMonth(1))+FS+"3");}
        void go(int by){if(!mode.equals("month")){view=view.plusYears((long)by*switch(mode){case "year"->1;case "decade"->10;default->100;});render();return;}YearMonth m=view.plusMonths((long)by*Math.max(1,delta));if((min==null||!m.atEndOfMonth().isBefore(min))&&(max==null||!m.atDay(1).isAfter(max)))showMonth(m,true);}
        void pick(LocalDate d,boolean user){if(!inRange(d))return;selected=d;showMonth(YearMonth.from(d),user);if(user){String extra=iso(d)+FS+iso(d);note.send("SELCHANGE",extra);note.send("SELECT",extra);}}
        boolean setMode(String next){if(!MODES.contains(next))return false;if(!mode.equals(next)){String old=mode;mode=next;render();note.send("VIEWCHANGE",mode+FS+old);}return true;}
        void renderPeriods(){
            int year=view.getYear(),base=mode.equals("year")?year:mode.equals("decade")?Math.floorDiv(year,10)*10:Math.floorDiv(year,100)*100;
            title.setText(mode.equals("year")?s(year):base+"-"+(base+(mode.equals("decade")?9:99)));
            grid.setLayout(new GridLayout(3,4));grid.removeAll();footer.setVisible(false);
            for(int i=0;i<12;i++){
                int k=i;int value=mode.equals("year")?i+1:base+(i-1)*(mode.equals("decade")?1:10);
                String label=mode.equals("year")?java.time.Month.of(value).getDisplayName(java.time.format.TextStyle.SHORT,locale):mode.equals("decade")?s(value):value+"-"+(value+9);
                JButton cell=new JButton(label);cell.setMargin(new Insets(1,1,1,1));cell.setEnabled(isEnabled());
                if(!mode.equals("year")&&(k==0||k==11))cell.setForeground(Color.GRAY);
                if(mode.equals("year")&&year==selected.getYear()&&value==selected.getMonthValue()||mode.equals("decade")&&value==selected.getYear())cell.setBackground(new Color(150,195,245));
                cell.addActionListener(e->{String old=mode;view=old.equals("year")?YearMonth.of(year,value):YearMonth.of(old.equals("century")?value+Math.floorMod(year,10):value,view.getMonthValue());setMode(MODES.get(MODES.indexOf(old)-1));});
                releaseOn(cell);grid.add(cell);
            }
            revalidate();repaint();
        }
        void render(){
            if(!mode.equals("month")){renderPeriods();return;}
            footer.setVisible(!noToday);grid.setLayout(new GridLayout(7,7));
            title.setText(view.format(DateTimeFormatter.ofPattern("MMMM yyyy",locale)));grid.removeAll();
            for(int i=0;i<7;i++)grid.add(new JLabel(DayOfWeek.of((i+firstDay)%7+1).getDisplayName(java.time.format.TextStyle.SHORT,locale),SwingConstants.CENTER));
            LocalDate first=first();for(int i=0;i<42;i++){
                LocalDate d=first.plusDays(i);JButton cell=new JButton(s(d.getDayOfMonth()));cells[i]=cell;cell.setMargin(new Insets(1,1,1,1));
                cell.setEnabled(isEnabled()&&inRange(d));if(!YearMonth.from(d).equals(view))cell.setForeground(Color.GRAY);
                if(d.equals(selected))cell.setBackground(new Color(150,195,245));
                if(d.equals(today))cell.setBorder(BorderFactory.createLineBorder(Color.BLUE));
                if((bold.getOrDefault(YearMonth.from(d),0L)&(1L<<(d.getDayOfMonth()-1)))!=0)cell.setFont(cell.getFont().deriveFont(Font.BOLD));
                cell.addActionListener(e->pick(d,true));releaseOn(cell);grid.add(cell);
            }
            footer.setText("Today: "+new java.text.SimpleDateFormat(regionalPattern(locale,false,false),locale).format(Date.from(today.atStartOfDay(ZoneId.systemDefault()).toInstant())));footer.setEnabled(isEnabled()&&inRange(today));
            revalidate();repaint();
        }
        @Override void enableChildren(boolean enabled){if(cells!=null){prev.setEnabled(enabled);next.setEnabled(enabled);render();}}
        void layoutAll(){doLayout();header.doLayout();grid.doLayout();}
        Rectangle box(Component c){return SwingUtilities.convertRectangle(c.getParent(),c.getBounds(),this);}
        Rectangle cellBox(int f,int l){Rectangle r=box(cells[f]);for(int i=f+1;i<=l;i++)r=r.union(box(cells[i]));return r;}
        String info(Rectangle r,LocalDate a,LocalDate b,String name,boolean sel){return String.join(FS,rect(r),iso(a),iso(b),name,yes(sel));}
        String gridInfo(String part,String q){
            layoutAll();if(!mode.equals("month"))return "";LocalDate f=first();String[] a=q.trim().split(" +");int row=n(a[0]),col=a.length>1?n(a[1]):-1;
            return switch(part){
                case "CONTROL"->info(new Rectangle(0,0,getWidth(),getHeight()),f,f.plusDays(41),"",false);
                case "CALENDAR"->info(new Rectangle(0,0,getWidth(),getHeight()),view.atDay(1),view.atEndOfMonth(),title.getText(),false);
                case "HEADER"->info(box(header),view.atDay(1),view.atEndOfMonth(),title.getText(),false);
                case "BODY"->info(cellBox(0,41),f,f.plusDays(41),"",false);
                case "ROW"->row<0||row>=6?"":info(cellBox(row*7,row*7+6),f.plusDays(row*7),f.plusDays(row*7+6),"",false);
                case "CELL"->{int k=row*7+col;if(row<0||row>=6||col<0||col>=7)yield "";LocalDate d=f.plusDays(k);yield info(box(cells[k]),d,d,cells[k].getText(),d.equals(selected));}
                case "PREV"->info(box(prev),null,null,"",false);case "NEXT"->info(box(next),null,null,"",false);case "FOOTER"->noToday?"":info(box(footer),null,null,"",false);
                default->"";
            };
        }
        String hit(int x,int y){layoutAll();Point p=new Point(x,y);if(!mode.equals("month"))return box(header).contains(p)?"TITLE":"NOWHERE";for(int i=0;i<42;i++)if(box(cells[i]).contains(p))return "DATE "+iso(first().plusDays(i));if(box(prev).contains(p))return "PREV";if(box(next).contains(p))return "NEXT";if(!noToday&&box(footer).contains(p))return "TODAY";return box(header).contains(p)?"TITLE":"NOWHERE";}
        void masks(LocalDate start,String a){int k=0;for(String v:a.trim().split(" +"))if(!v.isEmpty())bold.put(YearMonth.from(start).plusMonths(k++),Long.parseLong(v)&0xffffffffL);render();}
        public String op(String name,String a,String b,String z){
            switch(name){
                case "view":return a.isEmpty()?mode:yes(setMode(a));
                case "get":return iso(selected);
                case "set":if(a.isEmpty())return "0";try{selected=day(a);showMonth(YearMonth.from(selected),false);return "1";}catch(DateTimeException ex){return "0";}
                case "range":LocalDate lo=day(a),hi=day(b);if(lo!=null&&hi!=null&&lo.isAfter(hi))return "0";min=lo;max=hi;selected=clamp(selected);showMonth(YearMonth.from(selected),false);return "1";
                case "getRange":return iso(min)+FS+iso(max);
                case "today":if(!a.isEmpty()){today=day(a);render();}return iso(today);
                case "months":if(!a.equals("P"))return iso(view.atDay(1))+FS+iso(view.atEndOfMonth())+FS+"1";LocalDate f=first(),l=f.plusDays(41);return iso(f)+FS+iso(l)+FS+(java.time.temporal.ChronoUnit.MONTHS.between(YearMonth.from(f),YearMonth.from(l))+1);
                case "firstDay":if(!a.isEmpty()){firstDay=Math.floorMod(n(a),7);render();}return s(firstDay);
                case "dayState":masks(first(),a);return "1";
                case "dayStateFrom":masks(day(a),b);return "1";
                case "minRect":Dimension d=getPreferredSize();return d.width+" "+d.height;
                case "todayWidth":return noToday?"0":s(footer.getFontMetrics(footer.getFont()).stringWidth(footer.getText())+12);
                case "grid":return gridInfo(a,b);
                case "hit":return hit(n(a),n(b));
                default:throw Views.missing("mc."+name);
            }
        }
        public String msg(int m,int w,int l){return switch(m){case 0x1015->op("todayWidth","","","");case 0x1003->"1";case 0x1013->s(Math.max(1,delta));case 0x1014->{int old=Math.max(1,delta);delta=Math.max(0,w);yield s(old);}case 0x1004->yes(w==1);default->super.msg(m,w,l);};}
    }
    static final class DateTime extends Control {
        static final DateTimeFormatter ISO=DateTimeFormatter.ofPattern("uuuu-MM-dd'T'HH:mm:ss");
        final Views.Notice note;final JSpinner spinner;final JCheckBox check;final JButton drop;
        final Locale locale=Locale.getDefault(Locale.Category.FORMAT);
        final String defaultFormat,defaultJavaFormat;final boolean time,canParse;
        int mcFont;String fmt="",asked="";boolean queried;final Map<String,String> cb=new LinkedHashMap<>();
        final Map<String,Integer> cbSize=new LinkedHashMap<>();
        record Token(String text,boolean field){}
        List<Token> tokens=List.of();List<Integer> fields=List.of();List<String> callbacks=List.of();
        JPanel fieldView;JTextField parse;JComponent savedEditor;int selected=-1;String typed="";
        JPopupMenu popup;boolean mute;String low="",high="";
        DateTime(String opts,Views.Notice note){
            super(new BorderLayout());this.note=note;time=has(opts,"TIME");canParse=has(opts,"CANPARSE");defaultJavaFormat=regionalPattern(locale,time,has(opts,"LONG"));defaultFormat=windowsPattern(defaultJavaFormat);
            /* dev28: the arrows step the selected field, as Windows' up-down does */
            spinner=new JSpinner(new SpinnerDateModel(){
                @Override public Object getNextValue(){return stepped(1);}
                @Override public Object getPreviousValue(){return stepped(-1);}
            });setName("ood-dtp");spinner.setLocale(locale);check=has(opts,"SHOWNONE")?new JCheckBox("",true):null;if(check!=null)check.addFocusListener(focus);
            add(spinner);if(check!=null){add(check,BorderLayout.WEST);check.addActionListener(e->{enableChildren(isEnabled());changed();});}
            drop=time||has(opts,"UPDOWN")?null:new JButton("▾");
            if(drop!=null){drop.setName("ood-dtp-drop");drop.addFocusListener(focus);drop.setMargin(new Insets(0,2,0,2));add(drop,BorderLayout.EAST);drop.addActionListener(e->open());}
            format("");spinner.addChangeListener(e->{if(!mute){if(check!=null)check.setSelected(true);enableChildren(isEnabled());changed();refreshFields();ask();}});
        }
        static LocalDateTime local(Date d){return LocalDateTime.ofInstant(d.toInstant(),ZoneId.systemDefault());}
        /* (dev22, Claude (Fable 5.2)) A range's limit comes as a date without a time ("2026-11-01"): the
           low limit is that day's start, the high limit its end.  Until dev22 such a text raised
           DateTimeParseException, so setRange failed. */
        static Date date(String s){return date(s,false);}
        static Date date(String s,boolean dayEnd){
            LocalDateTime t=s.length()<=10?(dayEnd?LocalDate.parse(s).atTime(23,59,59):LocalDate.parse(s).atStartOfDay()):LocalDateTime.parse(s);
            return Date.from(t.atZone(ZoneId.systemDefault()).toInstant());
        }
        String get(){return local((Date)spinner.getValue()).format(ISO);}
        void changed(){if(!mute)note.send("DATETIMECHANGE",get()+FS+yes(check==null||check.isSelected()));}
        Date clamp(Date d){if(!low.isEmpty()&&d.before(date(low)))return date(low);if(!high.isEmpty()&&d.after(date(high,true)))return date(high,true);return d;}
        void set(String s,boolean user){
            String before=get();boolean wasValid=check==null||check.isSelected();
            mute=true;try{spinner.setValue(clamp(date(s)));if(check!=null)check.setSelected(true);enableChildren(isEnabled());}finally{mute=false;}
            if(user&&(!before.equals(get())||!wasValid))changed();if(!user)asked="";refreshFields();ask();
        }
        static String pattern(String s){
            StringBuilder p=new StringBuilder();for(int i=0;i<s.length();){
                char c=s.charAt(i);if(c=='\''){int start=i++;while(i<s.length()){if(s.charAt(i++)=='\''){if(i<s.length()&&s.charAt(i)=='\''){i++;continue;}break;}}p.append(s,start,i);continue;}
                int j=i+1;while(j<s.length()&&s.charAt(j)==c)j++;int len=j-i;
                if(c=='X'||c=='g')throw Views.missing("date callback/era format fields");
                if(c=='d'&&len>=3)p.append(len==3?"EEE":"EEEE");else if(c=='t')p.append("a");
                else if("dMyhHms".indexOf(c)>=0)p.append(s,i,j);
                else if(Character.isLetter(c))p.append("'").append(s,i,j).append("'");else p.append(s,i,j);i=j;
            }return p.toString();
        }
        static List<Token> tokenize(String f){
            List<Token> out=new ArrayList<>();for(int i=0;i<f.length();){
                char ch=f.charAt(i);if(ch=='\''){
                    i++;StringBuilder literal=new StringBuilder();while(i<f.length()){char x=f.charAt(i++);if(x=='\''){if(i<f.length()&&f.charAt(i)=='\''){literal.append(x);i++;continue;}break;}literal.append(x);}
                    out.add(new Token(literal.length()==0?"'":literal.toString(),false));continue;
                }
                int j=i+1;boolean field="dMyhHmstXg".indexOf(ch)>=0;if(field)while(j<f.length()&&f.charAt(j)==ch)j++;
                out.add(new Token(f.substring(i,j),field));i=j;
            }return out;
        }
        void format(String f){
            fmt=f;asked="";queried=false;cb.clear();cbSize.clear();parse=null;savedEditor=null;typed="";
            tokens=tokenize(f.isEmpty()?defaultFormat:f);List<Integer> ix=new ArrayList<>();Set<String> names=new LinkedHashSet<>();
            for(int i=0;i<tokens.size();i++){Token t=tokens.get(i);if(t.field&&!t.text.startsWith("g"))ix.add(i);if(t.field&&t.text.startsWith("X"))names.add(t.text);}
            fields=List.copyOf(ix);callbacks=List.copyOf(names);selected=fields.isEmpty()?-1:fields.get(0);
            /* dev28: every format is shown field by field, as Windows' picker is edited.  Ruling of the clarify
               chat, Claude (Opus 5.6), 31 Dec 2026, REQ-00018001.  Until dev27 a format without callback
               fields used Swing's text editor. */
            if(fieldView==null){
                fieldView=new JPanel();fieldView.setName("ood-dtp-view");fieldView.setLayout(new BoxLayout(fieldView,BoxLayout.X_AXIS));fieldView.setFocusable(true);fieldView.setBackground(UIManager.getColor("TextField.background"));
                fieldView.addFocusListener(focus);fieldView.addFocusListener(new FocusAdapter(){public void focusGained(FocusEvent e){refreshFields();}public void focusLost(FocusEvent e){typed="";refreshFields();}});
            }
            if(spinner.getEditor()!=fieldView)spinner.setEditor(fieldView);refreshFields();
            enableChildren(isEnabled());ask();
        }
        /** the text a person sees */
        String shownText(){
            if(parse!=null)return parse.getText();StringBuilder b=new StringBuilder();for(Token t:tokens)b.append(tokenText(t));return b.toString();
        }
        /** the date with field f changed by delta; a field wraps inside itself */
        LocalDateTime step(String f,LocalDateTime d,int delta){
            return switch(f.charAt(0)){
                case 'd'->f.length()>=3?d.plusDays(delta):d.withDayOfMonth(1+Math.floorMod(d.getDayOfMonth()-1+delta,d.toLocalDate().lengthOfMonth()));
                case 'M'->d.withMonth(1+Math.floorMod(d.getMonthValue()-1+delta,12));case 'y'->d.withYear(Math.max(1601,Math.min(9999,d.getYear()+delta)));
                case 'h','H'->d.withHour(Math.floorMod(d.getHour()+delta,24));case 'm'->d.withMinute(Math.floorMod(d.getMinute()+delta,60));case 's'->d.withSecond(Math.floorMod(d.getSecond()+delta,60));case 't'->d.withHour((d.getHour()+12)%24);default->d;};
        }
        /** the arrows' next value, held inside the range as the Up and Down keys are; null for a callback field */
        private Date stepped(int delta){
            typed="";if(selected<0||tokens.get(selected).text.startsWith("X"))return null;
            Date d=date(step(tokens.get(selected).text,local((Date)spinner.getValue()),delta).format(ISO));
            return clamp(d);
        }
        /* dev28: the picker's own focus notices.  Its parts (field view, F2 box, check box, drop button and
           calendar) are one control, so the question is asked after the focus has settled. */
        boolean focused;
        final FocusListener focus=new FocusAdapter(){public void focusGained(FocusEvent e){settle();}public void focusLost(FocusEvent e){settle();}};
        private javax.swing.Timer settling;
        private void settle(){
            if(settling==null){
                settling=new javax.swing.Timer(50,e->{
                    Component o=KeyboardFocusManager.getCurrentKeyboardFocusManager().getFocusOwner();
                    boolean now=popup!=null&&popup.isVisible()||o!=null&&SwingUtilities.isDescendingFrom(o,this);   // the open calendar is the picker too
                    if(now!=focused){focused=now;note.send(now?"NM_SETFOCUS":"NM_KILLFOCUS","");}
                });settling.setRepeats(false);
            }
            settling.restart();
        }
        void ask(){
            if(callbacks.isEmpty())return;String names=String.join(" ",callbacks);
            if(!queried){queried=true;note.send("FORMATQUERY",names);}
            String key=get()+"|"+fmt;if(!key.equals(asked)){asked=key;note.send("FORMAT",get()+FS+names);}
        }
        String tokenText(Token t){
            if(!t.field)return t.text;String f=t.text;if(f.startsWith("X"))return cb.getOrDefault(f,"");if(f.startsWith("g"))return "";
            String value=new java.text.SimpleDateFormat(pattern(f),locale).format((Date)spinner.getValue());
            if(f.equals("t"))return value.substring(0,1);if(f.equals("y"))return value.substring(value.length()-1);return value;
        }
        void refreshFields(){
            if(fieldView==null||parse!=null)return;fieldView.removeAll();
            for(int i=0;i<tokens.size();i++){
                Token t=tokens.get(i);JLabel label=new JLabel(tokenText(t));label.putClientProperty("html.disable",true);label.setText(tokenText(t));label.setFont(getFont());label.setEnabled(spinner.isEnabled());
                int w=cbSize.getOrDefault(t.text,0);if(t.field&&t.text.startsWith("X")&&w>0){Dimension pref=label.getPreferredSize();label.setPreferredSize(new Dimension(Math.max(w,pref.width),pref.height));}
                if(t.field&&fields.contains(i)){label.setName("ood-dtp-f");                          // dev28: named for tests
                    if(t.text.startsWith("X")){label.putClientProperty("data-cb",t.text);if(w>0)label.putClientProperty("min-width",w);}
                    final int index=i;label.addMouseListener(new MouseAdapter(){public void mousePressed(MouseEvent e){if(!spinner.isEnabled())return;selected=index;typed="";fieldView.requestFocusInWindow();refreshFields();}});
                    if(i==selected&&fieldView.isFocusOwner()){label.setOpaque(true);label.setBackground(UIManager.getColor("TextField.selectionBackground"));label.setForeground(UIManager.getColor("TextField.selectionForeground"));}
                }fieldView.add(label);
            }fieldView.revalidate();fieldView.repaint();
        }
        void endParse(boolean send){
            if(parse==null)return;String text=parse.getText();parse=null;JComponent editor=savedEditor;savedEditor=null;spinner.setEditor(editor);refreshFields();if(editor instanceof JSpinner.DateEditor standard)standard.getTextField().requestFocusInWindow();else editor.requestFocusInWindow();if(send)note.send("USERSTRING",get()+FS+text);
        }
        boolean key(KeyEvent e,int vk){
            if(parse!=null&&e.getComponent()==parse){if(vk==13||vk==27){endParse(vk==13);return true;}return false;}
            if(!spinner.isEnabled())return false;
            if(vk==113&&canParse&&(e.getComponent()==fieldView||e.getComponent() instanceof JFormattedTextField)){
                StringBuilder text=new StringBuilder();for(Token t:tokens)text.append(tokenText(t));savedEditor=spinner.getEditor();parse=new JTextField(text.toString());parse.setName("ood-dtp-parse");parse.addFocusListener(focus);parse.addFocusListener(new FocusAdapter(){public void focusLost(FocusEvent e){endParse(true);}});spinner.setEditor(parse);parse.requestFocusInWindow();parse.selectAll();return true;
            }
            if(fieldView==null||e.getComponent()!=fieldView)return false;
            if(vk==9)return false;
            if(vk==37||vk==39){int at=fields.indexOf(selected)+(vk==37?-1:1);if(at>=0&&at<fields.size())selected=fields.get(at);typed="";refreshFields();return true;}
            if(vk==115||(vk==40&&e.isAltDown())){if(drop!=null)open();return true;}
            if(vk==27&&popup!=null&&popup.isVisible()){popup.setVisible(false);return true;}

            if(vk==32&&check!=null){check.doClick(0);return true;}
            if(selected<0)return false;String f=tokens.get(selected).text;
            if(f.startsWith("X")){note.send("WMKEYDOWN",f+FS+get()+FS+vk);return true;}
            if(vk==38||vk==40){typed="";set(step(f,local((Date)spinner.getValue()),vk==38?1:-1).format(ISO),true);return true;}
            if(vk>=48&&vk<=57&&"dMyhHms".indexOf(f.charAt(0))>=0&&!(f.startsWith("d")&&f.length()>2)){
                LocalDateTime d=local((Date)spinner.getValue());char k=f.charAt(0);int max=switch(k){case 'd'->d.toLocalDate().lengthOfMonth();case 'M','h'->12;case 'y'->9999;case 'H'->23;default->59;};
                String digit=Character.toString((char)vk),candidate=typed+digit;if(candidate.length()>(k=='y'?4:2)||Integer.parseInt(candidate)>max)candidate=digit;typed=candidate;int v=Integer.parseInt(typed);
                if((k=='y'&&typed.length()<4)||v>max||(v==0&&"dMh".indexOf(k)>=0))return true;
                d=switch(k){case 'd'->d.withDayOfMonth(v);case 'M'->d.withMonth(v);case 'y'->d.withYear(Math.max(1601,v));case 'h'->d.withHour(v%12+(d.getHour()>=12?12:0));case 'H'->d.withHour(v);case 'm'->d.withMinute(v);case 's'->d.withSecond(v);default->d;};set(d.format(ISO),true);return true;
            }
            if(f.startsWith("t")&&(vk==65||vk==80)){LocalDateTime d=local((Date)spinner.getValue());set(d.withHour(d.getHour()%12+(vk==80?12:0)).format(ISO),true);return true;}
            return false;
        }
        void open(){
            if(popup!=null&&popup.isVisible()){popup.setVisible(false);return;}
            if(!isShowing())return;
            Month calendar=new Month("",(code,value)->{if(code.equals("SELECT")){popup.setVisible(false);if(fieldView!=null)fieldView.requestFocusInWindow();set(value.substring(0,10)+get().substring(10),true);/* closed first, as the page: CLOSEUP, then the change */}});
            calendar.op("set",get(),"","");calendar.op("range",low,high,"");popup=new JPopupMenu();popup.setName("ood-dtp-pop");popup.add(calendar);
            popup.addPopupMenuListener(new PopupMenuListener(){public void popupMenuWillBecomeVisible(PopupMenuEvent e){note.send("DROPDOWN","");}public void popupMenuWillBecomeInvisible(PopupMenuEvent e){note.send("CLOSEUP","");settle();}public void popupMenuCanceled(PopupMenuEvent e){}});
            popup.show(drop,0,drop.getHeight());
        }
        @Override void enableChildren(boolean enabled){if(spinner!=null){spinner.setEnabled(enabled&&(check==null||check.isSelected()));if(check!=null)check.setEnabled(enabled);if(drop!=null)drop.setEnabled(enabled);if(fieldView!=null){fieldView.setEnabled(spinner.isEnabled());refreshFields();}}}
        @Override public void dispose(){if(popup!=null)popup.setVisible(false);if(settling!=null)settling.stop();}
        public String msg(int m,int w,int l){return switch(m){case 0x1009->{mcFont=w;yield "0";}case 0x100A->s(mcFont);default->super.msg(m,w,l);};}
        public String op(String name,String a,String b,String z){
            switch(name){
                case "get":return get();case "set":typed="";set(a,false);return "1";
                case "valid":return yes(check==null||check.isSelected());
                case "none":if(check!=null){check.setSelected(false);enableChildren(isEnabled());}return "1";
                case "setUser":typed="";if(a.equals("NONE")){if(check!=null){check.setSelected(false);enableChildren(isEnabled());changed();}}else set(a,true);return "1";
                case "range":{
                    Date min=a.isEmpty()?null:date(a),max=b.isEmpty()?null:date(b,true);if(min!=null&&max!=null&&min.after(max))return "0";
                    low=a;high=b;mute=true;try{SpinnerDateModel model=(SpinnerDateModel)spinner.getModel();model.setStart(min);model.setEnd(max);spinner.setValue(clamp((Date)spinner.getValue()));}finally{mute=false;}refreshFields();ask();return "1";
                }
                case "getRange":return low+FS+high;
                case "format":format(a);return "1";
                case "cb":cb.put(a,b);refreshFields();return "1";
                case "cbSize":cbSize.put(a,Math.max(0,n(b)));refreshFields();return "1";
                case "close":dispose();return "1";
                default:throw Views.missing("dtp."+name);
            }
        }
    }
}
